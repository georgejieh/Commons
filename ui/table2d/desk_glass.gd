class_name DeskGlass
extends Control
## The sheet of glass on the brigade office's desk (ADR 0046), drawn in code over what is
## pressed under it: a thin bright bevel with its corners chipped, lit brighter along its
## top and left edges, its shadow on the wood round it, a brass clip holding each corner
## down, a faint sheen across it, and a film that clouds, scratches and at last cracks as
## the village spoils (BowlGrime.wear), the clips tarnishing with it. It holds no colour
## of its own and no frame, so it is never taken for
## the Glass Walls pane over the hand (GlassPane), green glass in a wooden frame. Drawn
## from a fixed seed, so the same glass comes out every time; it never takes a click.

## The seed the glass's chips, scratches and cracks are drawn from.
const SEED: int = 4613
## How far each corner clip stands out past the glass's corner, in pixels.
const CLIP_OUT: float = 4.0
## Where a clip's shadow falls from it, in pixels.
const CLIP_SHADOW: Vector2 = Vector2(2.0, 3.0)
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
	_draw_shadow(outline)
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
	_draw_lit_edges(spoiled)
	for corner: Vector2 in [Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)]:
		_draw_clip(corner, rng, spoiled)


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


## The glass's shadow on the wood outside its edge, falling down and right from the lamp,
## soft in three steps; nothing of it falls on the glass.
func _draw_shadow(outline: PackedVector2Array) -> void:
	var ink: Color = _desk.glass_shadow_ink
	for step: int in 3:
		var reach: float = float(step + 1) / 3.0
		var moved: PackedVector2Array = []
		for point: Vector2 in outline:
			moved.append(point + _desk.glass_shadow * reach)
		var grown: PackedVector2Array = Geometry2D.offset_polygon(moved, 2.0 * reach)[0]
		var shade: Color = Color(ink, ink.a / 3.0)
		# The shadow is moved off the glass, so nothing is left inside it as a hole.
		for piece: PackedVector2Array in Geometry2D.clip_polygons(grown, outline):
			draw_colored_polygon(piece, shade)


## The top and left edges lit brighter, as the lamp above and to the left catches them.
func _draw_lit_edges(spoiled: float) -> void:
	var lit: Color = _desk.lit_bevel.lerp(_desk.bevel_worn, spoiled)
	var wide: float = _desk.lit_bevel_width
	var bite: float = _desk.chips.y
	draw_line(Vector2(bite, wide / 2.0), Vector2(size.x - bite, wide / 2.0), lit, wide)
	draw_line(Vector2(wide / 2.0, bite), Vector2(wide / 2.0, size.y - bite), lit, wide)


## A brass clip over corner: two arms along the edges with a screw where they meet, a
## shadow under it on the glass. Worn at stage 0, darker and spotted as the stages go.
func _draw_clip(corner: Vector2, rng: RandomNumberGenerator, spoiled: float) -> void:
	var arm: Vector2 = _desk.clip_arm
	var inward: Vector2 = _inward(corner)
	var tarnish: float = 0.25 + 0.6 * spoiled
	var brass: Color = _desk.clip_brass.lerp(_desk.clip_tarnish, tarnish)
	var out: Vector2 = -inward * CLIP_OUT
	var arms: Array[Rect2] = _arms(corner)
	for piece: Rect2 in arms:
		draw_rect(Rect2(piece.position + CLIP_SHADOW, piece.size), Color(0, 0, 0, 0.35))
	for piece: Rect2 in arms:
		draw_rect(piece, brass)
		draw_rect(piece, brass.darkened(0.55), false, 1.0)
		draw_line(
			piece.position + Vector2(1, 1),
			Vector2(piece.end.x - 1, piece.position.y + 1),
			brass.lightened(0.35),
			1.0
		)
	for _spot: int in 2 + roundi(4.0 * spoiled):
		var at: Vector2 = (
			arms[rng.randi() % 2].position
			+ Vector2(rng.randf(), rng.randf()) * Vector2(arm.y, arm.y)
		)
		draw_circle(at, rng.randf_range(0.8, 2.0), Color(brass.darkened(0.5), 0.6))
	var screw: Vector2 = corner + out + inward * arm.y / 2.0
	draw_circle(screw, 3.5, brass.darkened(0.45))
	draw_circle(screw, 2.5, brass.lightened(0.15))
	draw_line(screw - Vector2(2.0, 1.0), screw + Vector2(2.0, 1.0), brass.darkened(0.6), 1.0)


## Each arm of the corner clips with its shadow, as drawn on screen: the board's corner
## brackets, which nothing on the table may come near.
func clip_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for corner: Vector2 in [Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)]:
		for piece: Rect2 in _arms(corner):
			var drawn: Rect2 = piece.merge(Rect2(piece.position + CLIP_SHADOW, piece.size))
			rects.append(Rect2(global_position + drawn.position, drawn.size))
	return rects


## Toward the glass from corner, across and down.
func _inward(corner: Vector2) -> Vector2:
	return Vector2(
		1.0 if corner.x < size.x / 2.0 else -1.0, 1.0 if corner.y < size.y / 2.0 else -1.0
	)


## A clip's two arms along the glass's edges at corner, in the glass's pixels.
func _arms(corner: Vector2) -> Array[Rect2]:
	var arm: Vector2 = _desk.clip_arm
	var inward: Vector2 = _inward(corner)
	var at: Vector2 = corner - inward * CLIP_OUT
	return [
		Rect2(at, Vector2(arm.x, arm.y) * inward).abs(),
		Rect2(at, Vector2(arm.y, arm.x) * inward).abs()
	]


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
