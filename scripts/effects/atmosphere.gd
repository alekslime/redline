class_name Atmosphere
extends Node3D
## Sky, sun, shadows, ambient light and haze. game.gd creates it.
## What each time of day looks like is in looks/*.tres; how much the machine spends on it is the
## quality setting (GameSettings.quality: low, medium, high, ultra).

const LOOKS: Array[String] = ["res://looks/midday.tres", "res://looks/golden_hour.tres", "res://looks/overcast.tres",
		"res://looks/night.tres", "res://looks/rain.tres", "res://looks/snow.tres", "res://looks/golden_overcast.tres",
		"res://looks/golden_rain.tres", "res://looks/golden_snow.tres", "res://looks/night_overcast.tres",
		"res://looks/night_rain.tres", "res://looks/night_snow.tres"]

@export var look: LookPreset

@export_group("Shadow quality (low, medium, high, ultra)")
@export var shadow_map_sizes: Array[int] = [1024, 4096, 4096, 8192]
@export var shadow_distances: Array[float] = [70.0, 150.0, 220.0, 350.0]   ## metres; further = less sharp up close
@export var lod_thresholds: Array[float] = [4.0, 1.0, 1.0, 1.0]   ## pixels of error allowed before a simpler version of a mesh is drawn

@export_group("Sharpness (low, medium, high, ultra)")

@export_group("Contact shadows (ambient occlusion)")
@export var ao_radius := 2.2            ## metres
@export var ao_strength := 4.6
@export var ao_on_sunlit := 0.45        ## how much it also darkens surfaces in direct sun

@export_group("Motion blur")
## Light and Strong, as in the settings. 1.0 = the shutter stays open for a whole 60 Hz frame.
@export var blur_strengths: Array[float] = [0.35, 0.8]
@export var blur_longest: Array[float] = [0.02, 0.045]       ## cap, as a fraction of the screen

@export_group("Glow")
@export var glow_intensity := 0.5
@export var glow_threshold := 1.6       ## above sunlit white, so only lamps and flames bloom

## Ultra takes medium too: with its real soft edges the high filter cost 9 ms more a frame (ten cars, 1080p,
## Quadro M3000M, 43.8 against 35.1 ms) and looked the same (tools/profile_shadows.gd).
const _FILTERS := [
	RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
	RenderingServer.SHADOW_QUALITY_SOFT_LOW,
	RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
	RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
]

static var _clouds: ImageTexture      ## made once and kept, so a restart does not wait for it again

var _quality := 2
var _blur: MotionBlur
var _compositor := Compositor.new()
var _env := Environment.new()
var _sun := DirectionalLight3D.new()
var _sky_mat := ShaderMaterial.new()
var _world := WorldEnvironment.new()


func _ready() -> void:
	_sky_mat.shader = load("res://shaders/sky.gdshader")
	_sky_mat.set_shader_parameter("cloud_noise", _cloud_texture())
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX    # bright areas roll off softly instead of clipping
	_env.glow_enabled = true
	_env.glow_bloom = 0.0
	_env.fog_enabled = true
	_env.fog_sky_affect = 0.0       # the sky has its own haze at the horizon
	_env.adjustment_enabled = true
	_world.environment = _env
	_world.compositor = _compositor
	add_child(_world)

	_sun.shadow_enabled = true
	add_child(_sun)

	_env.ssao_radius = ao_radius
	_env.ssao_intensity = ao_strength
	_env.ssao_light_affect = ao_on_sunlit
	_env.ssr_max_steps = 48
	_env.ssr_fade_in = 0.2

	set_motion_blur(GameSettings.motion_blur)
	set_quality(GameSettings.quality)
	set_resolution(GameSettings.resolution)
	set_look(GameSettings.look)


## Indoors: another environment and no sun (the showroom). null = outside again.
func go_inside(room: Environment) -> void:
	_world.environment = room if room else _env
	_sun.visible = room == null


func set_look(index: int) -> void:
	look = load(LOOKS[clampi(index, 0, LOOKS.size() - 1)])
	apply()


## Puts the current preset on screen. Call it again after changing a value in `look`.
func apply() -> void:
	_sun.rotation_degrees = Vector3(-look.sun_height, look.sun_direction, 0.0)
	_sun.light_energy = look.sun_energy
	_sun.light_color = look.sun_color
	_sun.shadow_enabled = look.sun_shadows
	_apply_softness()

	_sky_mat.set_shader_parameter("top_color", look.sky_top)
	_sky_mat.set_shader_parameter("horizon_color", look.sky_horizon)
	_sky_mat.set_shader_parameter("cloud_color", look.cloud_color)
	_sky_mat.set_shader_parameter("cloud_shade", look.cloud_shade)
	_sky_mat.set_shader_parameter("cloud_cover", look.cloud_cover)
	_sky_mat.set_shader_parameter("energy", look.sky_energy)
	_sky_mat.set_shader_parameter("stars", look.stars)

	_env.ambient_light_energy = look.ambient_energy
	_env.ambient_light_color = look.shadow_color
	_env.ambient_light_sky_contribution = 1.0 - look.shadow_neutral
	_env.fog_light_color = look.haze_color
	_env.fog_density = look.haze_density
	_env.tonemap_exposure = look.exposure
	_env.adjustment_contrast = look.contrast
	_env.adjustment_saturation = look.saturation
	_env.glow_intensity = glow_intensity
	_env.glow_hdr_threshold = glow_threshold
	_apply_reflections()


## Real soft edges and blended splits cost about 15 ms a frame on a Quadro M3000M, so only Ultra has
## them. The other levels blur the shadow edge instead, which looks close and is nearly free.
func _apply_softness() -> void:
	var ultra := _quality >= 3
	_sun.light_angular_distance = look.sun_softness if ultra else 0.0
	_sun.shadow_blur = 1.0 if ultra else 1.0 + look.sun_softness * 0.8
	_sun.directional_shadow_blend_splits = ultra


## Mirror images on the road are only worth their cost when it is wet.
func _apply_reflections() -> void:
	_env.ssr_enabled = look != null and look.wetness > 0.3 and _quality >= 2


## 0 = off, 1 = light, 2 = strong
func set_motion_blur(level: int) -> void:
	if level > 0 and _blur == null:
		_blur = MotionBlur.new()
	var effects: Array[CompositorEffect] = []
	if level > 0:
		_blur.strength = blur_strengths[level - 1]
		_blur.longest = blur_longest[level - 1]
		_blur.samples = 8 + 4 * level
		effects.append(_blur)
	_compositor.compositor_effects = effects


## The blur needs to know where the car is, to keep it sharp. game.gd calls this every frame.
## The `ghost` and the cars in `others` stay sharp too.
func follow_car(car: Car, ghost: Node3D = null, others: Array[Car] = []) -> void:
	if _blur:
		_blur.sharp_box = car.spec.sharp_box
		_blur.car_transform = car.get_global_transform_interpolated()
		_blur.wheel_centres.clear()
		for w in car.wheels():
			_blur.wheel_centres.append(w.get_global_transform_interpolated().origin)
		_blur.wheel_radius = car.wheel_radius
		_blur.wheel_half_width = 0.17 * maxf(1.0, car.wheel_radius / 0.34)
		if ghost and ghost.visible:
			_blur.other_box = car.spec.sharp_box         # the ghost is your own car
			_blur.other_transform = ghost.get_global_transform_interpolated()
		else:
			_blur.other_box = AABB()
		var sharp := []             # a new list: the one before may still be read while a frame is drawn
		for c in others:
			sharp.append([c.get_global_transform_interpolated(), c.spec.sharp_box])
		_blur.others = sharp


func _cloud_texture() -> ImageTexture:
	if _clouds == null:
		var n := FastNoiseLite.new()
		n.seed = 4
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.006
		n.fractal_octaves = 6
		n.domain_warp_enabled = true          # drawn-out wisps instead of round blobs
		n.domain_warp_amplitude = 40.0
		n.domain_warp_frequency = 0.008
		var img := n.get_seamless_image(512, 512)
		img.generate_mipmaps()
		_clouds = ImageTexture.create_from_image(img)
	return _clouds


## Draws the 3D view smaller and sharpens it up again. Menus and HUD always keep every pixel.
## `percent` 0 is Auto: the 3D view is drawn smaller while the graphics card can't keep up, see _process().
func set_resolution(percent: int) -> void:
	_auto = percent == 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), _auto)
	set_process(_auto)
	_auto_times.clear()
	_auto_wait = 1.0
	_draw_at(_auto_scale if _auto else percent / 100.0)


func _draw_at(scale: float) -> void:
	var view := get_viewport()
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 0.999 else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = scale


## Auto resolution: twice a second the graphics card's time for a frame (the middle one of the half second, so a
## single stutter does not count) decides how big the 3D view can be. Part of that time does not depend on the size
## (shadows, the models) and part grows with the pixels: time = fixed + per_pixel * scale². The two are measured
## from the times at two sizes, then the biggest size that stays under AUTO_AIM ms is taken; down at once, up 5 %
## at a time. Only the card's own time counts, so a slow processor does not make the picture worse for nothing.
const AUTO_AIM := 13.5            ## ms; 16.7 is 60 frames a second, the rest is room for busier moments
const AUTO_LEAST := 0.5
var _auto := false
var _auto_scale := 1.0
var _auto_times := PackedFloat32Array()
var _auto_wait := 0.0
var _auto_last := Vector2(-1.0, -1.0)   # the size before, and its time
var _auto_fixed := -1.0
var _auto_per := -1.0


func _process(delta: float) -> void:
	if not _auto:
		return
	_auto_wait -= delta
	var ms := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	if _auto_wait > 0.0 or ms <= 0.0:          # just changed: let the new size settle first
		return
	_auto_times.append(ms)
	if _auto_wait > -0.5:
		return
	_auto_times.sort()
	var now := _auto_times[_auto_times.size() / 2]
	_auto_times.clear()
	_auto_wait = 0.0
	var s := _auto_scale
	if _auto_last.x > 0.0 and absf(_auto_last.x - s) > 0.01:
		var per := (_auto_last.y - now) / (_auto_last.x * _auto_last.x - s * s)
		if per > 0.5:
			_auto_per = per if _auto_per < 0.0 else lerpf(_auto_per, per, 0.5)
	_auto_last = Vector2(s, now)
	if _auto_per < 0.0:
		_auto_per = 0.6 * now / (s * s)        # a guess until two sizes were measured
	_auto_fixed = maxf(0.0, now - _auto_per * s * s)
	var best := sqrt(maxf(0.0, AUTO_AIM - _auto_fixed) / _auto_per)
	var scale := s
	if best < s - 0.02:
		scale = maxf(AUTO_LEAST, floorf(maxf(best, s - 0.2) * 20.0) / 20.0)
	elif best > s + 0.07:
		scale = minf(1.0, s + 0.05)
	if not is_equal_approx(scale, s):
		_auto_scale = scale
		_draw_at(scale)
		_auto_wait = 0.5


func set_quality(level: int) -> void:
	level = clampi(level, 0, 3)
	_quality = level
	RenderingServer.directional_shadow_atlas_set_size(shadow_map_sizes[level], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(_FILTERS[level])
	_sun.directional_shadow_max_distance = shadow_distances[level]
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if level == 0 \
			else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_env.ssao_enabled = level >= 1
	_env.glow_enabled = level >= 1          # lamps and flames bloom; on a weak graphics chip it costs a few ms
	get_viewport().mesh_lod_threshold = lod_thresholds[level]
	RenderingServer.environment_set_ssao_quality(
			RenderingServer.ENV_SSAO_QUALITY_HIGH if level == 3 else RenderingServer.ENV_SSAO_QUALITY_LOW,
			level < 3, 0.5, 2, 50.0, 300.0)
	if look:
		_apply_softness()
		_apply_reflections()
