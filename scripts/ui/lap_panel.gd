class_name LapPanel
extends Control
## Lap number, the running time large, then best, last and the gap to your best lap, all lined up on the right edge
## at the top right. Set `clock`, the player's LapClock (game.gd does).
## Three thin lines stand for the sectors of the lap: yellow when faster than your best, red when slower.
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
var _label: Font
var _bars: Array[int] = [0, 0, 0]       # 0 = not driven yet, 1 = faster than the best, 2 = slower, 3 = first time
var _note := ""                         # e.g. "S2 -0.214"
var _note_slower := false
var _note_left := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = (-W - 40.0) * scale_factor
	offset_right = -40.0 * scale_factor
	offset_top = 30.0 * scale_factor
	offset_bottom = 300.0 * scale_factor
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_med = UiStyle.font(400)
	_bold = UiStyle.font(600)
	_label = UiStyle.label_font()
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
	var lap := ("%d/%d" % [mini(clock.lap, clock.laps), clock.laps]) if clock.laps > 0 else str(clock.lap)
	UiStyle.text(self, _med, Vector2(0, 26), lap, 25, UiStyle.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, W)
	UiStyle.text(self, _label, Vector2(0, 24), "LAP", 12, UiStyle.dim(0.7), HORIZONTAL_ALIGNMENT_RIGHT, W - UiStyle.text_width(_med, lap, 25) - 10.0)
	var now := Circuit.format_time(clock.lap_time if clock.running else -1.0)
	UiStyle.text(self, _bold, Vector2(0, 92), now, 64, UiStyle.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, W)
	var fresh := clock.best_time >= 0.0 and clock.best_time == clock.last_time
	var y := 136.0
	_row(y, "BEST", Circuit.format_time(clock.best_time), UiStyle.YELLOW if clock.best_time >= 0.0 else UiStyle.dim(0.6))
	y += 34.0
	_row(y, "LAST", Circuit.format_time(clock.last_time), UiStyle.YELLOW if fresh else UiStyle.dim(0.85))
	y += 34.0
	if ghost and ghost.gap_known:
		_shown_gap = lerpf(_shown_gap, ghost.gap, 0.2)      # or the last digits are only a flicker
		_row(y, "DELTA", "%+.3f" % _shown_gap, UiStyle.RED_LIT if _shown_gap > 0.005 else UiStyle.YELLOW)
		y += 34.0
	if not goal.is_empty():
		_row(y, goal[0].to_upper(), Circuit.format_time(goal[1]), UiStyle.WHITE)
		UiStyle.disc(self, Vector2(W - 130.0 - UiStyle.text_width(_label, goal[0].to_upper(), 12), y - 6.0), 5.0, goal[2])
		y += 34.0
	_draw_sectors(y - 18.0)
	_limits_row(y + 22.0)


## Once you have cut: warnings left in a race, or the seconds added, red once they cost time. Outside a race a cut
## only spoils the lap, which the lap time already shows.
func _limits_row(y: float) -> void:
	if limits == null or car == null or clock.laps <= 0:
		return
	var n := limits.cuts_of(car)
	if n == 0:
		return
	var penalty := limits.penalty_of(car)
	var text := "+%d s" % roundi(penalty) if penalty > 0.0 else "%d / %d" % [n, limits.warnings]
	_row(y, "TRACK LIMITS", text, UiStyle.RED_LIT if penalty > 0.0 else UiStyle.WHITE)


## The three lines under the times, and the last sector against the best below them.
func _draw_sectors(y: float) -> void:
	var each := (W - 2.0 * sector_gap) / 3.0
	for s in 3:
		var colour: Color = [UiStyle.dim(0.22), UiStyle.YELLOW, UiStyle.RED_LIT, UiStyle.WHITE][_bars[s]]
		var r := Rect2(s * (each + sector_gap), y, each, sector_bar_height)
		draw_rect(Rect2(r.position + Vector2(0, 1), r.size), UiStyle.SHADOW)
		draw_rect(r, colour)
	if _note_left > 0.0:
		var a := clampf(_note_left / 0.4, 0.0, 1.0)       # fades out at the end
		var c := UiStyle.RED_LIT if _note_slower else UiStyle.YELLOW
		UiStyle.text(self, _med, Vector2(0, y + 24.0), _note, 17, Color(c, a), HORIZONTAL_ALIGNMENT_RIGHT, W)


## A small spaced label and its value, both ending at the right edge.
func _row(y: float, label: String, value: String, colour: Color) -> void:
	UiStyle.text(self, _med, Vector2(0, y), value, 25, colour, HORIZONTAL_ALIGNMENT_RIGHT, W)
	UiStyle.text(self, _label, Vector2(0, y - 2.0), label, 12, UiStyle.dim(0.7), HORIZONTAL_ALIGNMENT_RIGHT, W - 118.0)
