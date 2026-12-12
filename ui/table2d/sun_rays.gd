class_name SunRays
extends RefCounted
## The poster's sun turning behind a takeover's band (Callout): every other wedge of a
## wheel of rays, drawn by the item it stands behind.

## How many rays the sun has; every other one is drawn.
const RAYS: int = 28
## The rays' opacity at full strength, from 0 to 1.
const ALPHA: float = 0.3
## How fast the rays turn, in radians a second.
const SPEED: float = 0.45


## Draws the rays on item from middle out to reach, the wheel turned by spin, in ink.
static func draw(item: CanvasItem, middle: Vector2, reach: float, spin: float, ink: Color) -> void:
	var wedge: float = TAU / RAYS
	for ray: int in range(0, RAYS, 2):
		var angle: float = spin + wedge * ray
		var points: PackedVector2Array = PackedVector2Array(
			[
				middle,
				middle + Vector2.from_angle(angle) * reach,
				middle + Vector2.from_angle(angle + wedge) * reach,
			]
		)
		item.draw_colored_polygon(points, ink)
