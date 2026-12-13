class_name ArtFrame
extends Control
## Printed placeholder frame for a Cadre's picture while it has no art: a ruled border and
## corner marks in faded ink, sized to the art so a picture can replace it without moving
## anything. Its ink fades with corruption stage.

## Distance of the outer rule from the frame's edge, in pixels.
const INSET: float = 4.0
## Length of each arm of a corner mark, in pixels.
const CORNER: float = 14.0


func _init(extent: Vector2 = Vector2.ZERO) -> void:
	custom_minimum_size = extent
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var grime: float = BowlGrime.wear()
	var ink: Color = Color(BowlGrime.aged(ScreenKit.FAINT_INK, grime * 0.4), 0.55)
	var outer: Rect2 = Rect2(Vector2.ZERO, size).grow(-INSET)
	draw_rect(outer, ink, false, 1.5)
	var inner: Rect2 = outer.grow(-5.0)
	draw_rect(inner, Color(ink, ink.a * 0.6), false, 1.0)
	for corner: Vector2 in [
		inner.position,
		Vector2(inner.end.x, inner.position.y),
		inner.end,
		Vector2(inner.position.x, inner.end.y)
	]:
		var toward: Vector2 = (inner.get_center() - corner).sign()
		draw_line(corner, corner + Vector2(toward.x * CORNER, 0), ink, 2.0)
		draw_line(corner, corner + Vector2(0, toward.y * CORNER), ink, 2.0)
