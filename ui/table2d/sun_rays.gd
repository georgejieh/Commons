class_name SunRays
extends RefCounted
## Draws the rotating sun rays behind a takeover band (Callout): every other wedge of a
## wheel of rays.

## Number of rays in the wheel; every other one is drawn.
const RAYS: int = 28
## Ray opacity at full strength, from 0 to 1.
const ALPHA: float = 0.3
## Rotation speed, in radians per second.
const SPEED: float = 0.45


## Draws the rays on `item`, centred on `middle`, out to `reach` pixels, rotated by `spin`
## radians, in colour `ink`.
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
