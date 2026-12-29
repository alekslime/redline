class_name SongCredit
extends CanvasLayer
## What is playing, for a few seconds when a song begins: slides in at the left with the title, and the artist below.
## In the menus in the bottom left corner, level with the key hints; in a race above the map and the driver aids.
## With the screen split top and bottom it stands at the bottom centre, the only place clear of both players' HUDs.

enum Place { MENU, RACE, SPLIT }

const SHOWN := 6.0          ## seconds
const TALL := 44.0
const SLIDE := 46.0         ## pixels it moves while it fades
const RACE_BOTTOM := 184.0  ## above the bottom of the screen: over the map (160) and the aids

var place := Place.MENU:
	set(value):
		place = value
		_box.queue_redraw()

var _box := Control.new()
var _title := ""
var _artist := ""
var _in := 0.0              # 0 = away, 1 = there
var _tween: Tween


func _init() -> void:
	layer = 11              # over the menus and their black cover
	process_mode = Node.PROCESS_MODE_ALWAYS
	_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.draw.connect(_draw_box)
	_box.visible = false
	add_child(_box)


func announce(title: String, artist: String) -> void:
	_title = title.to_upper()
	_artist = artist
	if not is_inside_tree():
		await ready
	if _tween:
		_tween.kill()
	_slide(0.0)
	_box.visible = true
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC)
	_tween.tween_method(_slide, 0.0, 1.0, 0.5).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(SHOWN)
	_tween.tween_method(_slide, 1.0, 0.0, 0.4).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_box.hide)


func _slide(value: float) -> void:
	_in = value
	_box.queue_redraw()


func _draw_box() -> void:
	var bold := UiStyle.font(600, false, 1)
	var plain := UiStyle.font(500)
	var x := MenuCard.MARGIN
	var y := _box.size.y - 19.0 - TALL
	match place:
		Place.RACE:
			x = 46.0 * 648.0 / 941.0 + 10.0         # the map's left edge
			y = _box.size.y - RACE_BOTTOM - TALL
		Place.SPLIT:
			x = (_box.size.x - UiStyle.text_width(bold, _title, 17)) * 0.5
	x -= SLIDE * (1.0 - _in)
	_box.draw_rect(Rect2(x - 10.0, y, 2.0, TALL), Color(UiStyle.YELLOW, _in))
	UiStyle.text(_box, UiStyle.label_font(), Vector2(x, y + 8.0), "NOW PLAYING", 8, UiStyle.dim(0.7 * _in))
	UiStyle.text(_box, bold, Vector2(x, y + 26.0), _title, 17, UiStyle.dim(_in))
	UiStyle.text(_box, plain, Vector2(x, y + 42.0), _artist, 13, UiStyle.dim(0.8 * _in))
