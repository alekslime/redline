class_name LapPanel
extends Control
## Lap number, running time, best and last time, top right. Set `clock`, the player's LapClock (game.gd does).
## Three thin bars stand for the sectors of the lap: white when faster than your best, red when slower.
## Drawing numbers are pixels of the 1672x941 design, scaled like the other HUD parts.

var clock: LapClock
var limits: TrackLimits           ## the track limits row: set with `car` (game.gd does)
var car: Car
@export var ghost: GhostCar
@export var scale_factor := 648.0 / 941.0

const W := 270.0

@export_group("Sectors")
@export var sector_show_seconds := 4.0        ## how long the time against your best stays after a sector
@export var sector_bar_height := 3.0          ## the three bars along the bottom edge of the panel
@export var sector_gap := 6.0

## The next medal, in practice and time trials: [name, seconds, colour]; empty = none
var goal: Array = []

var _shown_gap := 0.0
var _med: Font
var _bold: Font
var _bars: Array[int] = [0, 0, 0]       # 0 = not driven yet, 1 = faster than the best, 2 = slower, 3 = first time
var _note := ""                         # e.g. "S2 -0.214"
var _note_slower := false
var _note_left := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = (-W - 40.0) * scale_factor
	offset_right = -40.0 * scale_factor
	offset_top = 36.0 * scale_factor
	offset_bottom = 240.0 * scale_factor
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_med = UiStyle.font(500, true)
	_bold = UiStyle.font(700, true)
	if clock:
		clock.sector_completed.connect(_on_sector)


func _on_sector(s: int, time: float, best: float) -> void:
	if s == 0:
		_bars = [0, 0, 0]          # a new lap: the bars of the last one stayed until now
	if best < 0.0:
		_bars[s] = 3
		_note = "S%d  %s" % [s + 1, Circuit.format_time(time)]
		_note_slower = false
	else:
		var slower := time > best + 0.0005          # the same to the thousandth is not slower
		_bars[s] = 2 if slower else 1
		_note = "S%d  %+.3f" % [s + 1, time - best]
		_note_slower = slower
	_note_left = sector_show_seconds


func _process(delta: float) -> void:
	_note_left = maxf(_note_left - delta, 0.0)
	queue_redraw()


func _draw() -> void:
	if clock == null:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * scale_factor)
	draw_colored_polygon(UiStyle.slanted(Rect2(0, 0, W, 72)), UiStyle.slab(0.68))
	draw_colored_polygon(UiStyle.slanted(Rect2(0, 0, 22, 72)), UiStyle.RED)
	draw_string(_med, Vector2(40, 30), ("LAP %d / %d" % [mini(clock.lap, clock.laps), clock.laps]) if clock.laps > 0 else "LAP %d" % clock.lap, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiStyle.dim(0.75))
	var now := Circuit.format_time(clock.lap_time if clock.running else -1.0)
	draw_string(_bold, Vector2(36, 61), now, HORIZONTAL_ALIGNMENT_LEFT, -1, 34)
	_draw_sectors()
	var fresh := clock.best_time >= 0.0 and clock.best_time == clock.last_time
	_row(78, "BEST", clock.best_time, fresh)
	_row(112, "LAST", clock.last_time, false)
	var y := 146.0
	if not goal.is_empty():
		_row(y, goal[0], goal[1], false)
		draw_circle(Vector2(W - 148.0, y + 15.0), 6.0, goal[2], true, -1.0, true)
		y += 34.0
	if ghost and ghost.gap_known:
		_gap_row(y)
		y += 34.0
	_limits_row(y)


## Once you have cut: warnings left in a race, or the seconds added, red once they cost time. Outside a race a cut
## only spoils the lap, which the lap time already shows.
func _limits_row(y: float) -> void:
	if limits == null or car == null or clock.laps <= 0:
		return
	var n := limits.cuts_of(car)
	if n == 0:
		return
	var penalty := limits.penalty_of(car)
	draw_colored_polygon(UiStyle.slanted(Rect2(0, y, W, 30)), UiStyle.slab(0.55))
	draw_colored_polygon(UiStyle.slanted(Rect2(0, y, 13, 30)), UiStyle.RED_LIT if penalty > 0.0 else UiStyle.dim(0.7))
	draw_string(_med, Vector2(22, y + 22), "LIMITS", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiStyle.dim(0.75))
	var text := "+%d s" % roundi(penalty) if penalty > 0.0 else "warning %d / %d" % [n, limits.warnings]
	draw_string(_med, Vector2(100, y + 22), text, HORIZONTAL_ALIGNMENT_RIGHT, W - 122.0, 20,
			UiStyle.RED_LIT if penalty > 0.0 else UiStyle.WHITE)


## The three bars under the running time, and the last sector against the best at the top right.
func _draw_sectors() -> void:
	var x0 := 36.0
	var each := (W - 26.0 - x0 - 2.0 * sector_gap) / 3.0
	for s in 3:
		var colour: Color = [UiStyle.dim(0.16), UiStyle.WHITE, UiStyle.RED_LIT, UiStyle.dim(0.7)][_bars[s]]
		draw_colored_polygon(UiStyle.slanted(Rect2(x0 + s * (each + sector_gap), 72.0 - 4.0 - sector_bar_height, each, sector_bar_height)), colour)
	if _note_left > 0.0:
		var a := clampf(_note_left / 0.4, 0.0, 1.0)       # fades out at the end
		var c := UiStyle.RED_LIT if _note_slower else UiStyle.WHITE
		draw_string(_med, Vector2(0, 30), _note, HORIZONTAL_ALIGNMENT_RIGHT, W - 26.0, 17, Color(c, a))


## Time behind (+, with a red mark) or ahead (-) of the best lap, at this place on the track.
func _gap_row(y: float) -> void:
	_shown_gap = lerpf(_shown_gap, ghost.gap, 0.2)      # or the last digits are only a flicker
	draw_colored_polygon(UiStyle.slanted(Rect2(0, y, W, 30)), UiStyle.slab(0.55))
	if _shown_gap > 0.005:
		draw_colored_polygon(UiStyle.slanted(Rect2(0, y, 13, 30)), UiStyle.RED_LIT)
	draw_string(_med, Vector2(22, y + 22), "GAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiStyle.dim(0.75))
	draw_string(_med, Vector2(100, y + 22), "%+.2f" % _shown_gap, HORIZONTAL_ALIGNMENT_RIGHT, W - 122.0, 20)


## `highlight` = this time was just set
func _row(y: float, label: String, t: float, highlight: bool) -> void:
	draw_colored_polygon(UiStyle.slanted(Rect2(0, y, W, 30)), UiStyle.RED if highlight else UiStyle.slab(0.55))
	draw_string(_med, Vector2(22, y + 22), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiStyle.dim(0.75))
	draw_string(_med, Vector2(100, y + 22), Circuit.format_time(t), HORIZONTAL_ALIGNMENT_RIGHT, W - 122.0, 20)
