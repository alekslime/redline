class_name MotionBlur
extends CompositorEffect
## Camera motion blur that leaves the cars sharp, tyres included. atmosphere.gd adds it and keeps `car_transform`
## and the wheels up to date. The work is done on the graphics card: motion_blur_mask.glsl marks the cars, by the
## boxes around them, and motion_blur.glsl blurs the rest. (Not by the renderer's motion vectors: see the first of them.)

@export var strength := 0.55          ## fraction of one 60 Hz frame the shutter is open
@export var longest := 0.035          ## cap on the blur, as a fraction of the screen
@export var samples := 10

var car_transform := Transform3D.IDENTITY
var others: Array = []                ## more cars to keep sharp: [transform, box] of each, at most MOST_CARS - 1
var other_box := AABB()               ## the same for the ghost, which is see-through; empty = there is none
var other_transform := Transform3D.IDENTITY

var sharp_box := AABB()               ## the car, in its own space; starts just above the road
var wheel_centres: Array[Vector3] = []  ## the player's wheels in the world: they stay sharp down to the road
var wheel_radius := 0.0
var wheel_half_width := 0.0

const MOST_CARS := 12                 # as in motion_blur_mask.glsl
const BYTES := 64 + 16 + 64 + 64 + 16 + 16 + 96 * (1 + MOST_CARS)
const NONE := [0.0, 0.0, 0.0, 0.0]

var _rd: RenderingDevice
var _shader: RID
var _pipeline: RID
var _mask_shader: RID
var _mask_pipeline: RID
var _copy_shader: RID
var _copy_pipeline: RID
var _linear: RID
var _nearest: RID
var _buffer: RID
var _prev_vp: Projection
var _prev_pos := Vector3.ZERO
var _prev_usec := 0


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	RenderingServer.call_on_render_thread(_setup)


func _setup() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return          # headless or the Compatibility renderer: simply no blur
	_shader = _rd.shader_create_from_spirv((load("res://shaders/motion_blur.glsl") as RDShaderFile).get_spirv())
	_pipeline = _rd.compute_pipeline_create(_shader)
	_mask_shader = _rd.shader_create_from_spirv((load("res://shaders/motion_blur_mask.glsl") as RDShaderFile).get_spirv())
	_mask_pipeline = _rd.compute_pipeline_create(_mask_shader)
	_copy_shader = _rd.shader_create_from_spirv((load("res://shaders/motion_blur_copy.glsl") as RDShaderFile).get_spirv())
	_copy_pipeline = _rd.compute_pipeline_create(_copy_shader)
	var st := RDSamplerState.new()
	st.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	st.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_linear = _rd.sampler_create(st)
	_nearest = _rd.sampler_create(RDSamplerState.new())    # depth can't be smoothed
	_buffer = _rd.uniform_buffer_create(BYTES)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rd:
		for r in [_buffer, _linear, _nearest, _shader, _mask_shader, _copy_shader]:     # a pipeline goes with its shader
			if r.is_valid():
				_rd.free_rid(r)


func _render_callback(_type: int, data: RenderData) -> void:
	if _rd == null or not _pipeline.is_valid():
		return
	var buffers := data.get_render_scene_buffers() as RenderSceneBuffersRD
	var scene := data.get_render_scene_data()
	var size := buffers.get_internal_size()
	if size.x == 0 or size.y == 0:
		return
	var cam := scene.get_cam_transform()
	var vp := scene.get_cam_projection() * Projection(cam.affine_inverse())
	var now := Time.get_ticks_usec()
	var dt := (now - _prev_usec) / 1e6
	# No blur across a cut, after a pause, or on the first frame
	var ok := _prev_usec > 0 and dt < 0.2 and cam.origin.distance_to(_prev_pos) < 12.0
	var from := _prev_vp
	_prev_vp = vp
	_prev_pos = cam.origin
	_prev_usec = now
	if not ok:
		return

	var inv := vp.inverse()
	var floats := PackedFloat32Array()
	_add_matrix(floats, from * inv)
	# Scaled by frame time, so the blur looks the same at 40 and at 120 fps
	floats.append_array([strength * (1.0 / 60.0) / maxf(dt, 0.004), longest, float(samples), 0.0])
	_add_matrix(floats, inv)
	for i in 4:
		if i < wheel_centres.size():
			var c := wheel_centres[i]
			floats.append_array([c.x, c.y, c.z, wheel_radius])
		else:
			floats.append_array(NONE)
	var side := car_transform.basis.x.normalized()
	floats.append_array([side.x, side.y, side.z, wheel_half_width])
	floats.append_array([float(1 + others.size()), 0.0, 0.0, 0.0])
	_add_box(floats, other_transform, other_box, inv)
	_add_box(floats, car_transform, sharp_box, inv)
	for o: Array in others:
		_add_box(floats, o[0], o[1], inv)
	floats.resize(BYTES / 4)
	var bytes := floats.to_byte_array()
	_rd.buffer_update(_buffer, 0, bytes.size(), bytes)

	var usage := RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT \
			| RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	var temp := buffers.create_texture(&"redline", &"blur", RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,
			usage, RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, true, false)
	var mask := buffers.create_texture(&"redline", &"cars", RenderingDevice.DATA_FORMAT_R8_UNORM,
			RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT,
			RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, true, false)
	var marks: Array[RDUniform] = [
		_uniform(0, RenderingDevice.UNIFORM_TYPE_IMAGE, [mask]),
		_textured(1, _nearest, buffers.get_depth_layer(0)),
		_uniform(2, RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, [_buffer]),
	]
	_run(_mask_shader, _mask_pipeline, marks, size)
	var color := buffers.get_color_layer(0)
	var uniforms: Array[RDUniform] = [
		_textured(0, _linear, color),
		_textured(1, _nearest, buffers.get_depth_layer(0)),
		_uniform(2, RenderingDevice.UNIFORM_TYPE_IMAGE, [temp]),
		_uniform(3, RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, [_buffer]),
		_textured(4, _nearest, mask),
	]
	_run(_shader, _pipeline, uniforms, size)
	var back: Array[RDUniform] = [_textured(0, _nearest, temp), _uniform(1, RenderingDevice.UNIFORM_TYPE_IMAGE, [color])]
	_run(_copy_shader, _copy_pipeline, back, size)


func _run(shader: RID, pipeline: RID, uniforms: Array[RDUniform], size: Vector2i) -> void:
	var uset := UniformSetCacheRD.get_cache(shader, 0, uniforms)
	var list := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(list, pipeline)
	_rd.compute_list_bind_uniform_set(list, uset, 0)
	_rd.compute_list_dispatch(list, ceili(size.x / 8.0), ceili(size.y / 8.0), 1)
	_rd.compute_list_end()


func _textured(binding: int, sampler: RID, tex: RID) -> RDUniform:
	return _uniform(binding, RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, [sampler, tex])


func _uniform(binding: int, type: RenderingDevice.UniformType, ids: Array) -> RDUniform:
	var u := RDUniform.new()
	u.binding = binding
	u.uniform_type = type
	for id in ids:
		u.add_id(id)
	return u


func _add_box(to: PackedFloat32Array, at: Transform3D, box: AABB, inv: Projection) -> void:
	_add_matrix(to, Projection(at.affine_inverse()) * inv)
	to.append_array([box.position.x, box.position.y, box.position.z, 0.0, box.end.x, box.end.y, box.end.z, 0.0])


func _add_matrix(to: PackedFloat32Array, m: Projection) -> void:
	for c in 4:
		to.append_array([m[c].x, m[c].y, m[c].z, m[c].w])
