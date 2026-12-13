class_name DeskGlass
extends Control
## The sheet of glass on the brigade office's desk, drawn in code: bevel, shadow, corner
## clips and a film that clouds, scratches and cracks with BowlGrime.wear. It has no frame, so
## it is not mistaken for the Glass Walls pane (GlassPane). Drawn from a fixed seed; no input.

## Seed for the glass's chips, scratches and cracks.
const SEED: int = 4613
## How far each corner clip extends past the glass's corner, in pixels.
const CLIP_OUT: float = 4.0
## Offset of a clip's shadow from the clip, in pixels.
const CLIP_SHADOW: Vector2 = Vector2(2.0, 3.0)
## Number of points in a crack.
const CRACK_STEPS: int = 7
## Largest turn at each crack step, in radians.
const CRACK_TURN: float = 0.5

var _desk: DeskTop


func _init(desk: DeskTop) -> void:
	_desk = desk
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Wear of the glass, from 0 at stage 0 to 1 at the most wear.
static func worn() -> float:
	return clampf(inverse_lerp(BowlGrime.BASE_WEAR, 1.0, BowlGrime.wear()), 0.0, 1.0)


func _draw() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED
	var wear_level: float = DeskGlass.worn()
	var outline: PackedVector2Array = _outline(rng, wear_level)
	_draw_shadow(outline)
	var film: Color = Color(_desk.film, lerpf(_desk.cloud.x, _desk.cloud.y, wear_level))
	draw_colored_polygon(outline, film)
	_draw_sheen()
	_draw_scratches(rng, wear_level)
	if wear_level > _desk.crack_from:
		_draw_cracks(rng, inverse_lerp(_desk.crack_from, 1.0, wear_level))
	var closed: PackedVector2Array = outline.duplicate()
	closed.append(outline[0])
	draw_polyline(closed, _desk.edge_shade, _desk.bevel_width * 2.0)
	var light: Color = _desk.bevel.lerp(_desk.bevel_worn, wear_level)
	var inside: PackedVector2Array = Geometry2D.offset_polygon(outline, -_desk.bevel_width)[0]
	inside.append(inside[0])
	draw_polyline(inside, light, _desk.bevel_width)
	_draw_lit_edges(wear_level)
	for corner: Vector2 in [Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)]:
		_draw_clip(corner, rng, wear_level)


## The glass's outline: its four corners each chipped by a seeded bite that grows with wear.
func _outline(rng: RandomNumberGenerator, wear_level: float) -> PackedVector2Array:
	var points: PackedVector2Array = []
	var corners: Array[Vector2] = [Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)]
	for index: int in corners.size():
		var corner: Vector2 = corners[index]
		var previous_corner: Vector2 = corners[posmod(index - 1, corners.size())]
		var next_corner: Vector2 = corners[(index + 1) % corners.size()]
		var bite: float = (
			lerpf(_desk.chips.x, _desk.chips.y, wear_level) * rng.randf_range(0.6, 1.0)
		)
		points.append(corner + (previous_corner - corner).normalized() * bite)
		points.append(
			corner + ((previous_corner + next_corner) / 2.0 - corner).normalized() * bite * 0.4
		)
		points.append(
			corner + (next_corner - corner).normalized() * bite * rng.randf_range(0.5, 1.2)
		)
	return points


## Draws the glass's shadow on the wood outside its edge, falling down and right from the
## lamp, soft in three steps; nothing falls on the glass.
func _draw_shadow(outline: PackedVector2Array) -> void:
	var ink: Color = _desk.glass_shadow_ink
	for step: int in 3:
		var reach: float = float(step + 1) / 3.0
		var moved: PackedVector2Array = []
		for point: Vector2 in outline:
			moved.append(point + _desk.glass_shadow * reach)
		var expanded: PackedVector2Array = Geometry2D.offset_polygon(moved, 2.0 * reach)[0]
		var shade: Color = Color(ink, ink.a / 3.0)
		# Clip the glass out of the shadow so none falls on it.
		for piece: PackedVector2Array in Geometry2D.clip_polygons(expanded, outline):
			draw_colored_polygon(piece, shade)


## Draws the top and left edges brighter, as the lamp above and to the left catches them.
func _draw_lit_edges(wear_level: float) -> void:
	var lit: Color = _desk.lit_bevel.lerp(_desk.bevel_worn, wear_level)
	var lit_width: float = _desk.lit_bevel_width
	var bite: float = _desk.chips.y
	draw_line(
		Vector2(bite, lit_width / 2.0), Vector2(size.x - bite, lit_width / 2.0), lit, lit_width
	)
	draw_line(
		Vector2(lit_width / 2.0, bite), Vector2(lit_width / 2.0, size.y - bite), lit, lit_width
	)


## Draws a brass clip over `corner`: two arms along the edges with a screw where they meet,
## and a shadow on the glass. Tarnished at stage 0, darker and spotted as the stages advance.
func _draw_clip(corner: Vector2, rng: RandomNumberGenerator, wear_level: float) -> void:
	var arm: Vector2 = _desk.clip_arm
	var inward: Vector2 = _inward(corner)
	var tarnish: float = 0.25 + 0.6 * wear_level
	var brass: Color = _desk.clip_brass.lerp(_desk.clip_tarnish, tarnish)
	var outset: Vector2 = -inward * CLIP_OUT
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
	for _spot: int in 2 + roundi(4.0 * wear_level):
		var spot_pos: Vector2 = (
			arms[rng.randi() % 2].position
			+ Vector2(rng.randf(), rng.randf()) * Vector2(arm.y, arm.y)
		)
		draw_circle(spot_pos, rng.randf_range(0.8, 2.0), Color(brass.darkened(0.5), 0.6))
	var screw: Vector2 = corner + outset + inward * arm.y / 2.0
	draw_circle(screw, 3.5, brass.darkened(0.45))
	draw_circle(screw, 2.5, brass.lightened(0.15))
	draw_line(screw - Vector2(2.0, 1.0), screw + Vector2(2.0, 1.0), brass.darkened(0.6), 1.0)


## Rects of each clip arm with its shadow, in screen coordinates: the board's corner brackets,
## which nothing on the table may come near.
func clip_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for corner: Vector2 in [Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)]:
		for piece: Rect2 in _arms(corner):
			var drawn: Rect2 = piece.merge(Rect2(piece.position + CLIP_SHADOW, piece.size))
			rects.append(Rect2(global_position + drawn.position, drawn.size))
	return rects


## Direction from `corner` toward the glass, as (+-1, +-1).
func _inward(corner: Vector2) -> Vector2:
	return Vector2(
		1.0 if corner.x < size.x / 2.0 else -1.0, 1.0 if corner.y < size.y / 2.0 else -1.0
	)


## A clip's two arms along the glass's edges at corner, in the glass's pixels.
func _arms(corner: Vector2) -> Array[Rect2]:
	var arm: Vector2 = _desk.clip_arm
	var inward: Vector2 = _inward(corner)
	var origin: Vector2 = corner - inward * CLIP_OUT
	return [
		Rect2(origin, Vector2(arm.x, arm.y) * inward).abs(),
		Rect2(origin, Vector2(arm.y, arm.x) * inward).abs()
	]


## Draws two pale bands leaning across the glass, as the lamp catches it.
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


func _draw_scratches(rng: RandomNumberGenerator, wear_level: float) -> void:
	var count: int = roundi(lerpf(_desk.scratches.x, _desk.scratches.y, wear_level))
	var ink: Color = Color(_desk.bevel, _desk.scratch_alpha)
	for _scratch: int in count:
		var start: Vector2 = Vector2(rng.randf() * size.x, rng.randf() * size.y)
		var turn: float = rng.randf_range(-0.5, 0.5) + (PI if rng.randf() < 0.5 else 0.0)
		var length: float = rng.randf_range(_desk.scratch_length.x, _desk.scratch_length.y)
		var to: Vector2 = (start + Vector2.from_angle(turn) * length).clamp(Vector2.ZERO, size)
		draw_line(start, to, ink, 1.0, true)


## Draws cracks running in from the corners, more and longer as wear increases.
func _draw_cracks(rng: RandomNumberGenerator, depth: float) -> void:
	var count: int = maxi(1, ceili(_desk.cracks * depth))
	var corners: Array[Vector2] = [Vector2(size.x, 0.0), Vector2(0.0, size.y), size, Vector2.ZERO]
	var dark: Color = Color(BowlGrime.CRACK, 0.5)
	var light: Color = Color(_desk.bevel, 0.5)
	for index: int in count:
		var tip: Vector2 = corners[index % corners.size()]
		var heading: float = (size / 2.0 - tip).angle() + rng.randf_range(-0.4, 0.4)
		var step_length: float = size.y * 0.06 * (0.5 + depth)
		var crack: PackedVector2Array = [tip]
		for _point: int in CRACK_STEPS:
			heading += rng.randf_range(-CRACK_TURN, CRACK_TURN)
			tip += Vector2.from_angle(heading) * step_length * rng.randf_range(0.5, 1.2)
			crack.append(tip.clamp(Vector2.ZERO, size))
		draw_polyline(crack, dark, 1.5, true)
		var lit: PackedVector2Array = []
		for point: Vector2 in crack:
			lit.append(point + Vector2(1.0, -1.0))
		draw_polyline(lit, light, 1.0, true)


func _box() -> PackedVector2Array:
	return PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)])
