class_name BannerPhoto
extends Control
## Photograph of a villager's face on a banner, as on the seat card: the portrait inside an
## edge of old paper that is a share of the photograph's side. The paper is worn: its edge
## wanders, the top right corner is dog-eared with a shadowed flap, a tea ring stains it, the
## bottom left is rubbed thin, and grain and foxing cover it, all growing with BowlGrime.wear().
## The banner centres the photograph by its outline, the painted edge.

## Paper edge around the picture as a share of the photograph's side (5 px at 180 px); the
## wander narrows it to about 3 px in places.
const EDGE: float = 5.0 / 180.0
## Largest inward wander of the paper's edge, in pixels: x at stage 0, y at the last stage.
const WANDER: Vector2 = Vector2(2.0, 2.5)
## Spacing of the outline points along an edge, in pixels.
const EDGE_STEP: float = 4.0
## Approximate number of slow swells in the edge's wander along one side.
const SWELLS: float = 1.6
## Length of the dog-ear fold along each edge from the corner, as a share of the side: x at
## stage 0, y at the last stage.
const DOG_EAR: Vector2 = Vector2(10.0 / 180.0, 14.0 / 180.0)
## Opacity of the shadow under the folded flap, 0 to 1.
const FOLD_SHADOW: float = 0.3
## Tea ring radius as a share of the side.
const STAIN_SIZE: float = 0.05
## Tea ring opacity: x at stage 0, y at the last stage.
const STAIN: Vector2 = Vector2(0.24, 0.36)
## Strength of the rub at the bottom left corner: x at stage 0, y at the last stage.
const RUB: Vector2 = Vector2(0.3, 0.6)
## Reach of the rubbed patch from its corner, as a share of the side.
const RUB_REACH: float = 0.16
## Count of foxing specks and grain scratches: x at stage 0, y at the last stage.
const SPECKS: Vector2i = Vector2i(14, 60)
## Seed for the photograph's wear, offset by the face so each face wears the same every time.
const SEED: int = 6197

## The portrait inside the paper edge.
var picture: TextureRect = TextureRect.new()

var _outline: PackedVector2Array = []
var _salt: int = 0
var _wear: Control = Control.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	_wear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wear.draw.connect(_draw_wear)
	add_child(_wear)


## Shows `face` as a photograph `side` pixels square including the paper edge, pivoting on
## its centre; a null face hides it.
func show_face(face: Texture2D, side: float) -> void:
	picture.texture = face
	visible = face != null
	size = Vector2.ONE * side
	pivot_offset = size / 2.0
	var edge: float = BannerPhoto.edge_for(side)
	picture.position = Vector2.ONE * edge
	picture.size = size - Vector2.ONE * edge * 2.0
	_wear.size = size
	_salt = face.resource_path.hash() if face != null else 0
	_outline = _worn_outline()
	queue_redraw()
	_wear.queue_redraw()


## Paper edge width for a photograph `side` pixels square.
static func edge_for(side: float) -> float:
	return side * EDGE


## The paper's outline polygon, in the photograph's pixels.
func outline() -> PackedVector2Array:
	return _outline


## Smallest and largest x the painted paper reaches, as (min, max), in the photograph's pixels.
func painted_span() -> Vector2:
	var span: Vector2 = Vector2(INF, -INF)
	for point: Vector2 in _outline:
		span = Vector2(minf(span.x, point.x), maxf(span.y, point.x))
	return span if span.x <= span.y else Vector2(0.0, size.x)


func _draw() -> void:
	if _outline.size() < 3:
		return
	var wear_level: float = BowlGrime.wear()
	draw_colored_polygon(_outline, BannerPhoto.paper(wear_level))
	draw_polyline(
		_outline + PackedVector2Array([_outline[0]]), Color(ScreenKit.PAPER_EDGE, 0.5), 1.0
	)


## Paper colour at `wear_level`: the seat card's old paper, yellowed and darkened with wear.
static func paper(wear_level: float) -> Color:
	return ScreenKit.OLD_PAPER.lerp(BowlGrime.BONE, 0.25 * wear_level).darkened(0.1 * wear_level)


## Builds the paper outline: a square whose sides wander inward in slow seeded swells, one
## point per EDGE_STEP pixels, with the top right corner cut off for the dog-ear.
func _worn_outline() -> PackedVector2Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + _salt
	var wander: float = lerpf(WANDER.x, WANDER.y, BowlGrime.wear())
	var ends: PackedVector2Array = [Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)]
	var inward: PackedVector2Array = [Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2.RIGHT]
	var phases: PackedFloat32Array = []
	for _side: int in 8:
		phases.append(rng.randf_range(0.0, TAU))
	var points: PackedVector2Array = []
	for side: int in 4:
		var from: Vector2 = ends[side]
		var steps: int = maxi(ceili(from.distance_to(ends[(side + 1) % 4]) / EDGE_STEP), 1)
		for step: int in steps:
			var along: float = float(step) / steps
			var point: Vector2 = from.lerp(ends[(side + 1) % 4], along)
			point += inward[side] * _swell(along, phases[side * 2], phases[side * 2 + 1]) * wander
			if step == 0:
				var previous_side: int = (side + 3) % 4
				point += (
					inward[previous_side]
					* _swell(1.0, phases[previous_side * 2], phases[previous_side * 2 + 1])
					* wander
				)
			points.append(point)
	var clipped: Array[PackedVector2Array] = Geometry2D.clip_polygons(points, _fold())
	return clipped[0] if not clipped.is_empty() else points


## How far a side wanders inward at `along` (0 to 1), as a share of its maximum: two slow
## swells with phases `phase` and `second_phase`.
static func _swell(along: float, phase: float, second_phase: float) -> float:
	var swell: float = 0.5 + 0.38 * sin(TAU * SWELLS * along + phase)
	return clampf(swell + 0.12 * sin(TAU * SWELLS * 2.3 * along + second_phase), 0.0, 1.0)


## Length of the dog-ear fold along each edge from the top right corner, in pixels.
func _dog_ear() -> float:
	return size.x * lerpf(DOG_EAR.x, DOG_EAR.y, BowlGrime.wear())


## Triangle at the top right corner that the dog-ear cuts off, bounded by the fold diagonal
## from the fold length along the top to the same length down the right side.
func _fold() -> PackedVector2Array:
	var fold: float = _dog_ear()
	var past: float = WANDER.y + 2.0
	return PackedVector2Array(
		[
			Vector2(size.x - fold - past, -past),
			Vector2(size.x + past, -past),
			Vector2(size.x + past, fold + past),
		]
	)


## Draws the dog-ear flap: the cut-off corner reflected over the fold diagonal onto the
## print, with a shadow under it.
func _draw_flap(wear_level: float) -> void:
	var square: PackedVector2Array = [
		Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)
	]
	var line: float = size.x - _dog_ear()
	for corner: PackedVector2Array in Geometry2D.intersect_polygons(square, _fold()):
		var flap: PackedVector2Array = []
		var shade: PackedVector2Array = []
		for point: Vector2 in corner:
			# Reflect across the fold diagonal, y = x - line.
			var turned: Vector2 = Vector2(point.y + line, point.x - line)
			flap.append(turned)
			shade.append(turned + Vector2(-1.0, 1.0))
		_wear.draw_colored_polygon(shade, Color(ScreenKit.INK, FOLD_SHADOW))
		_wear.draw_colored_polygon(
			flap, BannerPhoto.paper(wear_level).darkened(0.08 + 0.1 * wear_level)
		)
		_wear.draw_polyline(
			flap + PackedVector2Array([flap[0]]), Color(ScreenKit.PAPER_EDGE, 0.5), 1.0
		)


## Draws the wear over the picture and paper: a rubbed-thin bottom left corner, a tea ring,
## grain and foxing, and the dog-ear flap on top. Everything stays on the paper.
func _draw_wear() -> void:
	if _outline.size() < 3:
		return
	var wear_level: float = BowlGrime.wear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + _salt + 1
	_draw_stain(rng, wear_level)
	var reach: float = size.x * RUB_REACH
	var rubbed: Color = Color(BannerPhoto.paper(wear_level), lerpf(RUB.x, RUB.y, wear_level) / 3.0)
	for ring: int in 3:
		var radius: float = reach * (0.45 - ring * 0.12)
		_wear.draw_circle(Vector2(reach * 0.55, size.y - reach * 0.55), radius, rubbed)
	var keep: float = WANDER.y + 1.0
	var inside: Rect2 = Rect2(Vector2.ONE * keep, size - Vector2.ONE * keep * 2.0)
	var speck: Color = Color(BowlGrime.TEA, 0.18 + 0.3 * wear_level)
	var grain: Color = Color(ScreenKit.OLD_PAPER, 0.08 + 0.08 * wear_level)
	var count: int = roundi(lerpf(SPECKS.x, SPECKS.y, wear_level))
	for spot: int in count:
		var speck_pos: Vector2 = inside.position + Vector2(rng.randf(), rng.randf()) * inside.size
		if (
			speck_pos.x > size.x - size.x * DOG_EAR.y * 2.0
			and speck_pos.y < size.x * DOG_EAR.y * 2.0
		):
			continue
		if spot % 2 == 0:
			_wear.draw_circle(speck_pos, rng.randf_range(0.4, 1.1), speck)
			continue
		var run: Vector2 = (
			Vector2.from_angle(rng.randf_range(-0.3, 0.3)) * rng.randf_range(4.0, 12.0)
		)
		var scratch: PackedVector2Array = [speck_pos, speck_pos + run]
		for segment: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(
			scratch, _outline
		):
			_wear.draw_polyline(segment, grain, 1.0)
	_draw_flap(wear_level)


## Draws a tea ring across one side, over the paper's edge and the picture's rim, clipped to
## the paper: a faint wash inside a darker rim. `rng` picks the side and position.
func _draw_stain(rng: RandomNumberGenerator, wear_level: float) -> void:
	var radius: float = size.x * STAIN_SIZE * (1.0 + 0.3 * wear_level)
	var along: float = rng.randf_range(0.35, 0.65)
	var edge: float = BannerPhoto.edge_for(size.x)
	var centres: Array[Vector2] = [
		Vector2(edge * 0.6, size.y * along),
		Vector2(size.x - edge * 0.6, size.y * along),
		Vector2(size.x * along, size.y - edge * 0.6),
	]
	var ring_center: Vector2 = centres[rng.randi_range(0, centres.size() - 1)]
	var ink: float = lerpf(STAIN.x, STAIN.y, wear_level)
	for ring: int in 2:
		var ring_points: PackedVector2Array = []
		for step: int in 24:
			var wobble: float = 1.0 + rng.randf_range(-0.08, 0.08)
			var point_radius: float = radius * (1.0 - ring * 0.18) * wobble
			ring_points.append(ring_center + Vector2.from_angle(TAU * step / 24.0) * point_radius)
		var colour: Color = Color(BowlGrime.TEA, ink * (0.55 if ring == 0 else 0.45))
		for piece: PackedVector2Array in Geometry2D.intersect_polygons(ring_points, _outline):
			_wear.draw_colored_polygon(piece, colour)
