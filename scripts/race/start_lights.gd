class_name StartLights
extends Control
## The five start lights at the top of the screen, with a tone for each. Set `race` (test_track.gd does).
## Drawing numbers are pixels of the 1672x941 design, scaled like the other HUD parts.

@export var race: Race
@export var scale_factor := 648.0 / 941.0
@export_range(0.0, 1.0) var volume := 0.35

const R := 25.0
const GAP := 72.0
const BOX := Vector2(GAP * 5.0 + 24.0, 84.0)

var _lit := 0
var _player := AudioStreamPlayer.new()
var _low: AudioStreamWAV
var _high: AudioStreamWAV
var _tween: Tween


func _ready() -> void:
	_player.bus = &"Interface"
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_left = -BOX.x * 0.5 * scale_factor
	offset_right = BOX.x * 0.5 * scale_factor
	offset_top = 110.0 * scale_factor
	offset_bottom = offset_top + BOX.y * scale_factor
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	_low = _tone(440.0, 0.16)
	_high = _tone(880.0, 0.5)
	_player.volume_db = linear_to_db(volume)
	add_child(_player)
	race.light_on.connect(_on_light)
	race.lights_out.connect(_on_out)


## Dark lamps while the car waits on the grid, nothing in practice.
func reset() -> void:
	if _tween:
		_tween.kill()
	_lit = 0
	modulate.a = 1.0 if race.state == Race.State.LIGHTS else 0.0
	queue_redraw()


func _on_light(count: int) -> void:
	_lit = count
	_play(_low)
	queue_redraw()


func _on_out() -> void:
	_lit = 0
	_play(_high)
	queue_redraw()
	_tween = create_tween()
	_tween.tween_interval(0.7)
	_tween.tween_property(self, "modulate:a", 0.0, 0.4)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * scale_factor)
	draw_colored_polygon(UiStyle.slanted(Rect2(Vector2.ZERO, BOX)), UiStyle.slab(0.8))
	for i in Race.LIGHTS:
		var c := Vector2(BOX.x * 0.5 + (i - 2) * GAP, BOX.y * 0.5)
		if i < _lit:
			for ring in 4:      # a soft halo
				draw_circle(c, R + 3.0 + ring * 3.0, Color(UiStyle.RED_LIT, 0.1), true, -1.0, true)
			draw_circle(c, R, UiStyle.RED_LIT, true, -1.0, true)
			draw_circle(c, R * 0.62, Color(1.0, 0.36, 0.33), true, -1.0, true)
		else:
			draw_circle(c, R, UiStyle.dim(0.07), true, -1.0, true)
			draw_circle(c, R, UiStyle.dim(0.22), false, 2.0, true)


func _play(tone: AudioStreamWAV) -> void:
	_player.stream = tone
	_player.play()


## A plain tone with soft ends, made here so no sound file is needed.
func _tone(hz: float, seconds: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * seconds)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var edge := minf(minf(t / 0.008, (seconds - t) / 0.06), 1.0)
		data.encode_s16(i * 2, int((sin(TAU * hz * t) + 0.25 * sin(TAU * hz * 2.0 * t)) * edge * 16000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.data = data
	return s
