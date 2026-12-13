class_name RefusalMark
extends RefCounted
## How the tutorial slip (TutorialSlip) shows a refused action under reduced motion instead
## of its pulse: the paper darkens toward red for a moment, in its torn shape, and a red
## cross is drawn in its top right corner, so the refusal does not rely on colour alone.

## How far the paper darkens toward red, from 0 to 1.
const TINT: float = 0.35
## Seconds the tint and the cross hold.
const SECONDS: float = 0.6
## Side length of the cross's box.
const CROSS: float = 22.0
## Distance in from the slip's top right corner to the cross's box.
const CROSS_INSET: float = 12.0
## Width of the cross's two strokes.
const CROSS_WIDTH: float = 4.0


## The cross's rectangle on a slip of size `extent`, in the slip's own pixels.
static func cross_rect(extent: Vector2) -> Rect2:
	return Rect2(Vector2(extent.x - CROSS_INSET - CROSS, CROSS_INSET), Vector2.ONE * CROSS)


## The colour drawn over the paper: red at TINT alpha when `is_on`, else transparent.
static func tint(is_on: bool) -> Color:
	return Color(CommonsTheme.STYLE.vermilion, TINT if is_on else 0.0)


## Draws the mark on `slip` over its paper: the red tint in the paper's shape, then the
## cross, faded with the wear level.
static func draw(slip: Control, paper: RoomBox) -> void:
	paper.draw_shape(slip.get_canvas_item(), Rect2(Vector2.ZERO, slip.size), tint(true))
	var cross_box: Rect2 = cross_rect(slip.size)
	var ink: Color = BowlGrime.faded(CommonsTheme.STYLE.vermilion, BowlGrime.wear())
	# Offset the strokes slightly so the cross looks hand drawn.
	var skew: Vector2 = Vector2(1.5, -1.0)
	var down_stroke: PackedVector2Array = [
		cross_box.position, cross_box.get_center() + skew, cross_box.end
	]
	slip.draw_polyline(down_stroke, ink, CROSS_WIDTH, true)
	var up_stroke: PackedVector2Array = [
		Vector2(cross_box.end.x + 1.0, cross_box.position.y + 1.0),
		cross_box.get_center() - skew,
		Vector2(cross_box.position.x - 1.0, cross_box.end.y),
	]
	slip.draw_polyline(up_stroke, ink, CROSS_WIDTH, true)
