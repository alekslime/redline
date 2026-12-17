class_name Atmosphere
extends Node3D
## Sky, sun, shadows, ambient light and haze. test_track.gd creates it.
## What each time of day looks like is in looks/*.tres; how much the machine spends on it is the
## quality setting (GameSettings.quality: low, medium, high, ultra).

const LOOKS: Array[String] = ["res://looks/midday.tres", "res://looks/golden_hour.tres", "res://looks/overcast.tres"]

@export var look: LookPreset

@export_group("Shadow quality (low, medium, high, ultra)")
@export var shadow_map_sizes: Array[int] = [2048, 4096, 4096, 8192]
@export var shadow_distances: Array[float] = [100.0, 150.0, 220.0, 350.0]   ## metres; further = less sharp up close

@export_group("Glow")
@export var glow_intensity := 0.5
@export var glow_threshold := 1.6       ## above sunlit white, so only lamps and flames bloom

const _FILTERS := [
	RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
	RenderingServer.SHADOW_QUALITY_SOFT_LOW,
	RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
	RenderingServer.SHADOW_QUALITY_SOFT_HIGH,
]

static var _clouds: ImageTexture      ## made once and kept, so a restart does not wait for it again

var _quality := 2
var _env := Environment.new()
var _sun := DirectionalLight3D.new()
var _sky_mat := ShaderMaterial.new()


func _ready() -> void:
	_sky_mat.shader = load("res://sky.gdshader")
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
	var world := WorldEnvironment.new()
	world.environment = _env
	add_child(world)

	_sun.shadow_enabled = true
	add_child(_sun)

	set_quality(GameSettings.quality)
	set_look(GameSettings.look)


func set_look(index: int) -> void:
	look = load(LOOKS[clampi(index, 0, LOOKS.size() - 1)])
	apply()


## Puts the current preset on screen. Call it again after changing a value in `look`.
func apply() -> void:
	_sun.rotation_degrees = Vector3(-look.sun_height, look.sun_direction, 0.0)
	_sun.light_energy = look.sun_energy
	_sun.light_color = look.sun_color
	_apply_softness()

	_sky_mat.set_shader_parameter("top_color", look.sky_top)
	_sky_mat.set_shader_parameter("horizon_color", look.sky_horizon)
	_sky_mat.set_shader_parameter("cloud_color", look.cloud_color)
	_sky_mat.set_shader_parameter("cloud_shade", look.cloud_shade)
	_sky_mat.set_shader_parameter("cloud_cover", look.cloud_cover)
	_sky_mat.set_shader_parameter("energy", look.sky_energy)

	_env.ambient_light_energy = look.ambient_energy
	_env.fog_light_color = look.haze_color
	_env.fog_density = look.haze_density
	_env.tonemap_exposure = look.exposure
	_env.adjustment_contrast = look.contrast
	_env.adjustment_saturation = look.saturation
	_env.glow_intensity = glow_intensity
	_env.glow_hdr_threshold = glow_threshold


## Real soft edges and blended splits cost about 15 ms a frame on a Quadro M3000M, so only Ultra has
## them. The other levels blur the shadow edge instead, which looks close and is nearly free.
func _apply_softness() -> void:
	var ultra := _quality >= 3
	_sun.light_angular_distance = look.sun_softness if ultra else 0.0
	_sun.shadow_blur = 1.0 if ultra else 1.0 + look.sun_softness * 0.8
	_sun.directional_shadow_blend_splits = ultra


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


func set_quality(level: int) -> void:
	level = clampi(level, 0, 3)
	_quality = level
	RenderingServer.directional_shadow_atlas_set_size(shadow_map_sizes[level], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(_FILTERS[level])
	_sun.directional_shadow_max_distance = shadow_distances[level]
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if level == 0 \
			else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	if look:
		_apply_softness()
