class_name DeskGlass
extends Control
## The sheet of glass on the brigade office's desk (ADR 0046), drawn in code over what is
## pressed under it: a thin bright bevel with its corners chipped, a faint sheen across
## it, and a film that clouds, scratches and at last cracks as the village spoils
## (BowlGrime.wear). It holds no colour of its own and no frame, so it is never taken for
## the Glass Walls pane over the hand (GlassPane), green glass in a wooden frame. Drawn
## from a fixed seed, so the same glass comes out every time; it never takes a click.

## The seed the glass's chips, scratches and cracks are drawn from.
const SEED: int = 4613
## How many points a crack has.
const CRACK_STEPS: int = 7
## How far each step of a crack may turn, in radians.
const CRACK_TURN: float = 0.5

var _desk: DeskTop


func _init(desk: DeskTop) -> void:
	_desk = desk
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## How worn the glass is, from 0 at stage 0 to 1 at the most wear.
static func worn() -> float:
	return clampf(inverse_lerp(BowlGrime.BASE_WEAR, 1.0, BowlGrime.wear()), 0.0, 1.0)


func _draw() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED
	var spoiled: float = DeskGlass.worn()
	var outline: PackedVector2Array = _outline(rng, spoiled)
	var film: Color = Color(_desk.film, lerpf(_desk.cloud.x, _desk.cloud.y, spoiled))
	draw_colored_polygon(outline, film)
	_draw_sheen()
	_draw_scratches(rng, spoiled)
	if spoiled > _desk.crack_from:
		_draw_cracks(rng, inverse_lerp(_desk.crack_from, 1.0, spoiled))
	var closed: PackedVector2Array = outline.duplicate()
	closed.append(outline[0])
	draw_polyline(closed, _desk.edge_shade, _desk.bevel_width * 2.0)
	var light: Color = _desk.bevel.lerp(_desk.bevel_worn, spoiled)
	var inside: PackedVector2Array = Geometry2D.offset_polygon(outline, -_desk.bevel_width)[0]
	inside.append(inside[0])
	draw_polyline(inside, light, _desk.bevel_width)


## The glass's edge, its four corners each chipped by a seeded bite that grows with wear.
func _outline(rng: RandomNumberGenerator, spoiled: float) -> PackedVector2Array:
	var made: PackedVector2Array = []
	var corners: Array[Vector2] = [Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)]
	for index: int in corners.size():
		var corner: Vector2 = corners[index]
		var before: Vector2 = corners[posmod(index - 1, corners.size())]
		var after: Vector2 = corners[(index + 1) % corners.size()]
		var bite: float = lerpf(_desk.chips.x, _desk.chips.y, spoiled) * rng.randf_range(0.6, 1.0)
		made.append(corner + (before - corner).normalized() * bite)
		made.append(corner + ((before + after) / 2.0 - corner).normalized() * bite * 0.4)
		made.append(corner + (after - corner).normalized() * bite * rng.randf_range(0.5, 1.2))
	return made


## Two pale bands leaning across the glass, as the lamp catches it.
func _draw_sheen() -> void:
	var lean: float = tan(deg_to_rad(_desk.sheen_lean)) * size.y
	var bands: Vector3 = _desk.sheen_bands
	var from: float = size.x * 0.58
	var light: Color = Color(1.0, 0.98, 0.92, _desk.sheen)
	for band: Vector2 in [Vector2(from, bands.x), Vector2(from + bands.x + bands.z, bands.y)]:
		var quad: PackedVector2Array = [
			Vector2(band.x + lean, 0.0),
			Vector2(band.x + band.y + lean, 0.0),
			Vector2(band.x + band.y, size.y),
			Vector2(band.x, size.y),
		]
		var clipped: Array[PackedVector2Array] = Geometry2D.intersect_polygons(quad, _box())
		for piece: PackedVector2Array in clipped:
			draw_colored_polygon(piece, light)


func _draw_scratches(rng: RandomNumberGenerator, spoiled: float) -> void:
	var count: int = roundi(lerpf(_desk.scratches.x, _desk.scratches.y, spoiled))
	var ink: Color = Color(_desk.bevel, _desk.scratch_alpha)
	for _scratch: int in count:
		var at: Vector2 = Vector2(rng.randf() * size.x, rng.randf() * size.y)
		var turn: float = rng.randf_range(-0.5, 0.5) + (PI if rng.randf() < 0.5 else 0.0)
		var long: float = rng.randf_range(_desk.scratch_length.x, _desk.scratch_length.y)
		var to: Vector2 = (at + Vector2.from_angle(turn) * long).clamp(Vector2.ZERO, size)
		draw_line(at, to, ink, 1.0, true)


## Cracks running in from the corners, more and longer as the wear goes on.
func _draw_cracks(rng: RandomNumberGenerator, depth: float) -> void:
	var count: int = maxi(1, ceili(_desk.cracks * depth))
	var corners: Array[Vector2] = [Vector2(size.x, 0.0), Vector2(0.0, size.y), size, Vector2.ZERO]
	var dark: Color = Color(BowlGrime.CRACK, 0.5)
	var light: Color = Color(_desk.bevel, 0.5)
	for index: int in count:
		var at: Vector2 = corners[index % corners.size()]
		var heading: float = (size / 2.0 - at).angle() + rng.randf_range(-0.4, 0.4)
		var step: float = size.y * 0.06 * (0.5 + depth)
		var line: PackedVector2Array = [at]
		for _point: int in CRACK_STEPS:
			heading += rng.randf_range(-CRACK_TURN, CRACK_TURN)
			at += Vector2.from_angle(heading) * step * rng.randf_range(0.5, 1.2)
			line.append(at.clamp(Vector2.ZERO, size))
		draw_polyline(line, dark, 1.5, true)
		var lit: PackedVector2Array = []
		for point: Vector2 in line:
			lit.append(point + Vector2(1.0, -1.0))
		draw_polyline(lit, light, 1.0, true)


func _box() -> PackedVector2Array:
	return PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)])
