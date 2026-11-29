class_name RoomEdge
extends StyleBox
## The gold edge of what has the focus (ADR 0044), traced on the shape of a part, or round
## the control's own box for a part that has no outline of its own. The gold is the one a
## ready choice has.

## How wide the edge is, in pixels.
const WIDTH: float = 4.0
## How far outside a plain box the edge runs, in pixels.
const CLEAR: float = 3.0

var _outline: PackedVector2Array


func _init(part_name: String) -> void:
	_outline = RoomKit.part(part_name).outline


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	trace(to_canvas_item, rect, _outline)


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow(CLEAR + WIDTH)


## Draws the edge of a thing of box on the canvas item to: its outline, in shares of box,
## or the box itself when it has none.
static func trace(to: RID, box: Rect2, outline: PackedVector2Array = []) -> void:
	var line: PackedVector2Array = []
	if outline.is_empty():
		var round_it: Rect2 = box.grow(CLEAR)
		line = [
			round_it.position,
			Vector2(round_it.end.x, round_it.position.y),
			round_it.end,
			Vector2(round_it.position.x, round_it.end.y),
			round_it.position,
		]
	else:
		for point: Vector2 in outline:
			line.append(box.position + point * box.size)
	RenderingServer.canvas_item_add_polyline(to, line, [ScreenKit.GOLD], WIDTH, true)
