class_name CarWall
extends Control
## Small pictures of cars with their names: the ones that are yours lit, the ones still to win dark with a lock.
## The career uses it for the cars of a championship and for the ones a race has won.

const BOX := Vector2(118.0, 66.0)
const GAP := Vector2(10.0, 30.0)

var heading := ""
var _cars: Array[int] = []
var _across := 5


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## `cars`: indices into GameSettings.CARS; `across`: how many in a row.
func show_cars(title: String, cars: Array[int], across := 5) -> void:
	heading = title
	_cars = cars
	_across = across
	var rows := ceili(float(cars.size()) / across)
	size = Vector2(across * (BOX.x + GAP.x) - GAP.x, 18.0 + rows * (BOX.y + GAP.y))
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-12.0, -10.0, size.x + 24.0, size.y + 10.0), UiStyle.slab(0.55))        # the names read on any picture
	UiStyle.text(self, UiStyle.label_font(), Vector2(0, 8), heading, 8, UiStyle.dim(0.75))
	for n in _cars.size():
		var i := _cars[n]
		var mine := Championship.owns(i)
		var at := Vector2(n % _across, n / _across) * (BOX + GAP) + Vector2(0, 18.0)
		var box := Rect2(at, BOX)
		var pic := GaragePanel.picture_of(i)
		if pic:
			var ps := pic.get_size()
			var k := minf(ps.x / BOX.x, ps.y / BOX.y)
			draw_texture_rect_region(pic, box, Rect2((ps - BOX * k) * 0.5, BOX * k), Color.WHITE if mine else Color(0.28, 0.28, 0.3))
		draw_rect(box.grow(-0.5), UiStyle.dim(0.3 if mine else 0.14), false, 1.0)
		if not mine:
			draw_lock(self, box.get_center(), 0.75)
		UiStyle.text(self, UiStyle.font(500 if mine else 400), at + Vector2(0, BOX.y + 14.0), (load(GameSettings.CARS[i]) as CarSpec).label, 10,
				UiStyle.dim(0.95 if mine else 0.65), HORIZONTAL_ALIGNMENT_LEFT, BOX.x)


## A small padlock around `centre`.
static func draw_lock(on: CanvasItem, centre: Vector2, alpha: float) -> void:
	on.draw_arc(centre + Vector2(0, -3.0), 4.5, PI, TAU, 12, UiStyle.dim(alpha), 1.6, true)
	on.draw_rect(Rect2(centre + Vector2(-6.5, -2.5), Vector2(13.0, 10.0)), UiStyle.dim(alpha))
