class_name RoomEdge
extends StyleBox
## The gold edge of what has the focus (ADR 0044), traced on the shape of a part, or round
## the control's own box for a part that has no outline of its own. The gold is the one a
## ready choice has.

## How wide the edge is, in pixels.
const WIDTH: float = 3.0
## How far off the thing's shape the edge stands, in pixels, so it never reads as a rim.
const CLEAR: float = 3.0
## How much wider than the edge, at each side, the ink under a keyed edge is.
const KEYLINE: float = 2.0

var _outline: PackedVector2Array


func _init(part_name: String) -> void:
	_outline = RoomKit.part(part_name).outline


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	trace(to_canvas_item, rect, _outline)


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow(CLEAR + WIDTH)


## Draws the edge of a thing of box on the canvas item to: round its outline, in shares of
## box, or round the box itself when it has none.
static func trace(
	to: RID, box: Rect2, outline: PackedVector2Array = [], keyed: bool = false
) -> void:
	ink(to, line(box, outline), keyed)


## Draws the edge along a line of points on the canvas item to. keyed lays a line of ink
## under the gold, KEYLINE wider at each side, for an edge over a ground as bright as the
## gold is: the title's sky and wheat, where gold alone is lost.
static func ink(to: RID, along: PackedVector2Array, keyed: bool = false) -> void:
	if keyed:
		var under: float = WIDTH + 2.0 * KEYLINE
		RenderingServer.canvas_item_add_polyline(to, along, [ScreenKit.INK], under, true)
	RenderingServer.canvas_item_add_polyline(to, along, [ScreenKit.GOLD], WIDTH, true)


## The closed line the edge is drawn along: the shape grown so the edge's inner side stands
## CLEAR off it.
static func line(box: Rect2, outline: PackedVector2Array = []) -> PackedVector2Array:
	var shape: PackedVector2Array = []
	if outline.is_empty():
		shape = [
			box.position,
			Vector2(box.end.x, box.position.y),
			box.end,
			Vector2(box.position.x, box.end.y)
		]
	else:
		for point: Vector2 in outline:
			shape.append(box.position + point * box.size)
	var grown: Array[PackedVector2Array] = Geometry2D.offset_polygon(
		shape, CLEAR + WIDTH / 2.0, Geometry2D.JOIN_MITER
	)
	var drawn: PackedVector2Array = grown[0] if not grown.is_empty() else shape
	drawn.append(drawn[0])
	return drawn
