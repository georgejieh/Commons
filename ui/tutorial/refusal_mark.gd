class_name RefusalMark
extends RefCounted
## How Wang's slip (TutorialSlip) shows a refused action under reduced motion, in place of
## its pulse (ADR 0035): its own paper darkens toward the refusal's red for a moment, in its
## torn shape, and two quick strokes of red pencil cross its top right corner, so the
## refusal does not rest on colour alone. Nothing else in the game wears a square frame,
## which the slip once did here.

## How far the paper darkens toward the refusal's red, from 0 to 1.
const TINT: float = 0.35
## Seconds the tint and the cross hold.
const SECONDS: float = 0.6
## The side of the cross's box inside the slip's top right corner.
const CROSS: float = 22.0
## How far in from the slip's top right corner the cross sits.
const CROSS_INSET: float = 12.0
## The width of the cross's two strokes.
const CROSS_WIDTH: float = 4.0


## Where the cross is drawn on a slip of extent, in its own pixels.
static func cross_rect(extent: Vector2) -> Rect2:
	return Rect2(Vector2(extent.x - CROSS_INSET - CROSS, CROSS_INSET), Vector2.ONE * CROSS)


## What the paper is darkened with, drawn over it in its own shape: the refusal's red at
## TINT while on, and nothing otherwise.
static func tint(on: bool) -> Color:
	return Color(CommonsTheme.STYLE.vermilion, TINT if on else 0.0)


## Draws the mark on slip over its paper: the paper again, multiplied by the red, then the
## cross, its red pencil fading with the wear.
static func draw(slip: Control, paper: RoomBox) -> void:
	paper.draw_shape(slip.get_canvas_item(), Rect2(Vector2.ZERO, slip.size), tint(true))
	var box: Rect2 = cross_rect(slip.size)
	var ink: Color = BowlGrime.faded(CommonsTheme.STYLE.vermilion, BowlGrime.wear())
	# Not quite straight and not quite meeting.
	var bend: Vector2 = Vector2(1.5, -1.0)
	var fall: PackedVector2Array = [box.position, box.get_center() + bend, box.end]
	slip.draw_polyline(fall, ink, CROSS_WIDTH, true)
	var rise: PackedVector2Array = [
		Vector2(box.end.x + 1.0, box.position.y + 1.0),
		box.get_center() - bend,
		Vector2(box.position.x - 1.0, box.end.y),
	]
	slip.draw_polyline(rise, ink, CROSS_WIDTH, true)
