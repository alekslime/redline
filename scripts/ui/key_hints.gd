class_name KeyHints
extends Control
## The keys of the open screen, bottom right: each key in a thin outlined box, what it does beside it in small
## spaced capitals. menu_system.gd fills it with show_keys().

var dark := false            ## dark letters, for the light grey of the car selection

var _keys: Array = []        # [key, what it does]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -900.0
	offset_right = -MenuCard.MARGIN
	offset_top = -50.0
	offset_bottom = -26.0


## Pairs like ["ENTER", "Select"].
func show_keys(pairs: Array) -> void:
	_keys = pairs
	queue_redraw()


func _draw() -> void:
	var ink := UiStyle.INK if dark else UiStyle.WHITE
	var key_font := UiStyle.font(500, false, 1)
	var word_font := UiStyle.label_font()
	var x := size.x
	var y := size.y * 0.5
	for i in range(_keys.size() - 1, -1, -1):
		var key: String = _keys[i][0]
		var word: String = (_keys[i][1] as String).to_upper()
		var ww := UiStyle.text_width(word_font, word, 8)
		x -= ww
		UiStyle.text(self, word_font, Vector2(x, y + 3.0), word, 8, Color(ink, 0.8))
		var kw := UiStyle.text_width(key_font, key, 8) + 9.0
		x -= kw + 6.0
		draw_rect(Rect2(x, y - 7.0, kw, 14.0), Color(ink, 0.55), false, 1.0)
		UiStyle.text(self, key_font, Vector2(x + 4.5, y + 3.0), key, 8, ink)
		x -= 17.0
