class_name BannerPhoto
extends Control
## A villager's face on a banner, as it is on the seat card: a printed photograph, the
## portrait inside an edge of the card's old paper all round (fix 19: a bare square of the
## portrait's art let its red sun run into the red band, and in grayscale the sun read as a
## bite out of the picture). The edge is a share of the photograph's side, so it scales
## with it. Nothing in the village is new (art/STYLE.md), and the wear is drawn large
## enough to read through the film at a banner's size (fix 20: a 0.2 px wander, a 5 px
## thumbed corner and faint grain measured as a clean keyline): at stage 0 the paper's
## width wanders along each side between about 3 and 5 px on a cut-in's, the top right
## corner is dog-eared, its flap folded over the print with a shadow under it, a tea ring
## stains the print across its edge and the picture's rim, the print is rubbed thin at the
## bottom left and grain and foxing lie over the paper, and each stage wanders, folds,
## stains, rubs and fouls it further (BowlGrime.wear()). The outline it draws is its
## painted edge, which the banner centres it by.

## The paper edge round the picture, as a share of the photograph's side: 5 px on a
## cut-in's, which the paper's wander narrows to about 3 in places.
const EDGE: float = 5.0 / 180.0
## How far the paper's edge wanders in off true at most, at stage 0 (x) and at the last
## stage (y), in px.
const WANDER: Vector2 = Vector2(2.0, 2.5)
## Between the points the edge wanders at, in pixels.
const EDGE_STEP: float = 4.0
## How many slow swells the edge's wander makes along a side, about.
const SWELLS: float = 1.6
## The dog-eared corner's fold, how far along each edge from the corner, as a share of the
## side, at stage 0 and at the last stage.
const DOG_EAR: Vector2 = Vector2(10.0 / 180.0, 14.0 / 180.0)
## The ink under the folded flap, from 0 to 1.
const FOLD_SHADOW: float = 0.3
## The tea ring's radius as a share of the side.
const STAIN_SIZE: float = 0.05
## The tea ring's ink at stage 0 and at the last stage.
const STAIN: Vector2 = Vector2(0.24, 0.36)
## How much of the print the rubbed corner has lost, at stage 0 and at the last stage.
const RUB: Vector2 = Vector2(0.3, 0.6)
## The rubbed patch's reach from its corner, as a share of the side.
const RUB_REACH: float = 0.16
## Foxing specks and grain scratches on the photograph, at stage 0 and at the last stage.
const SPECKS: Vector2i = Vector2i(14, 60)
## Seeds the photograph's wear, moved on by the face, so a face is worn the same each time.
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


## Shows face as a photograph whose paper, edge and all, is side pixels square, its middle
## its pivot; with no face, shows nothing.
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


## The paper edge round the picture on a photograph side pixels square.
static func edge_for(side: float) -> float:
	return side * EDGE


## The outline the paper is painted to, in the photograph's own pixels.
func outline() -> PackedVector2Array:
	return _outline


## How far the painted paper reaches across the photograph, (least, most), in its pixels.
func painted_span() -> Vector2:
	var span: Vector2 = Vector2(INF, -INF)
	for point: Vector2 in _outline:
		span = Vector2(minf(span.x, point.x), maxf(span.y, point.x))
	return span if span.x <= span.y else Vector2(0.0, size.x)


func _draw() -> void:
	if _outline.size() < 3:
		return
	var worn: float = BowlGrime.wear()
	draw_colored_polygon(_outline, BannerPhoto.paper(worn))
	draw_polyline(
		_outline + PackedVector2Array([_outline[0]]), Color(ScreenKit.PAPER_EDGE, 0.5), 1.0
	)


## The paper at a wear: the seat card's old paper, yellowed and darkened as it ages.
static func paper(worn: float) -> Color:
	return ScreenKit.OLD_PAPER.lerp(BowlGrime.BONE, 0.25 * worn).darkened(0.1 * worn)


## The paper's outline: square, each side wandering in off true in slow swells, seeded by
## the face, a point every EDGE_STEP pixels, with the top right corner folded off along a
## diagonal for the dog-ear.
func _worn_outline() -> PackedVector2Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + _salt
	var wander: float = lerpf(WANDER.x, WANDER.y, BowlGrime.wear())
	var ends: PackedVector2Array = [Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)]
	var inward: PackedVector2Array = [Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2.RIGHT]
	var phases: PackedFloat32Array = []
	for _side: int in 8:
		phases.append(rng.randf_range(0.0, TAU))
	var made: PackedVector2Array = []
	for side: int in 4:
		var from: Vector2 = ends[side]
		var steps: int = maxi(ceili(from.distance_to(ends[(side + 1) % 4]) / EDGE_STEP), 1)
		for step: int in steps:
			var along: float = float(step) / steps
			var at: Vector2 = from.lerp(ends[(side + 1) % 4], along)
			at += inward[side] * _swell(along, phases[side * 2], phases[side * 2 + 1]) * wander
			if step == 0:
				var before: int = (side + 3) % 4
				at += (
					inward[before]
					* _swell(1.0, phases[before * 2], phases[before * 2 + 1])
					* wander
				)
			made.append(at)
	var clipped: Array[PackedVector2Array] = Geometry2D.clip_polygons(made, _fold())
	return clipped[0] if not clipped.is_empty() else made


## How far in a side wanders at along, from 0 to 1 of its wander: two slow swells.
static func _swell(along: float, phase: float, second: float) -> float:
	var swell: float = 0.5 + 0.38 * sin(TAU * SWELLS * along + phase)
	return clampf(swell + 0.12 * sin(TAU * SWELLS * 2.3 * along + second), 0.0, 1.0)


## How far along each edge from the top right corner the dog-ear folds, in pixels.
func _dog_ear() -> float:
	return size.x * lerpf(DOG_EAR.x, DOG_EAR.y, BowlGrime.wear())


## The corner the dog-ear folds off: a triangle past the fold's diagonal, which runs from
## the dog-ear's length along the top to as far down the right side.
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


## The dog-ear's flap: the corner the fold took off, turned over the diagonal onto the
## print, its shadow under it.
func _draw_flap(worn: float) -> void:
	var square: PackedVector2Array = [
		Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)
	]
	var line: float = size.x - _dog_ear()
	for corner: PackedVector2Array in Geometry2D.intersect_polygons(square, _fold()):
		var flap: PackedVector2Array = []
		var shade: PackedVector2Array = []
		for point: Vector2 in corner:
			# Across the fold's diagonal, y = x - line.
			var turned: Vector2 = Vector2(point.y + line, point.x - line)
			flap.append(turned)
			shade.append(turned + Vector2(-1.0, 1.0))
		_wear.draw_colored_polygon(shade, Color(ScreenKit.INK, FOLD_SHADOW))
		_wear.draw_colored_polygon(flap, BannerPhoto.paper(worn).darkened(0.08 + 0.1 * worn))
		_wear.draw_polyline(
			flap + PackedVector2Array([flap[0]]), Color(ScreenKit.PAPER_EDGE, 0.5), 1.0
		)


## Over the picture and its paper: the print rubbed thin toward the bottom left corner,
## where a thumb holds it, a tea ring, grain and foxing, more as the stage wears it, all of
## it on the paper and never past its edge, and the dog-ear's flap over it all.
func _draw_wear() -> void:
	if _outline.size() < 3:
		return
	var worn: float = BowlGrime.wear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + _salt + 1
	_draw_stain(rng, worn)
	var reach: float = size.x * RUB_REACH
	var rubbed: Color = Color(BannerPhoto.paper(worn), lerpf(RUB.x, RUB.y, worn) / 3.0)
	for ring: int in 3:
		var radius: float = reach * (0.45 - ring * 0.12)
		_wear.draw_circle(Vector2(reach * 0.55, size.y - reach * 0.55), radius, rubbed)
	var keep: float = WANDER.y + 1.0
	var inside: Rect2 = Rect2(Vector2.ONE * keep, size - Vector2.ONE * keep * 2.0)
	var speck: Color = Color(BowlGrime.TEA, 0.18 + 0.3 * worn)
	var grain: Color = Color(ScreenKit.OLD_PAPER, 0.08 + 0.08 * worn)
	var count: int = roundi(lerpf(SPECKS.x, SPECKS.y, worn))
	for spot: int in count:
		var at: Vector2 = inside.position + Vector2(rng.randf(), rng.randf()) * inside.size
		if at.x > size.x - size.x * DOG_EAR.y * 2.0 and at.y < size.x * DOG_EAR.y * 2.0:
			continue
		if spot % 2 == 0:
			_wear.draw_circle(at, rng.randf_range(0.4, 1.1), speck)
			continue
		var run: Vector2 = (
			Vector2.from_angle(rng.randf_range(-0.3, 0.3)) * rng.randf_range(4.0, 12.0)
		)
		var line: PackedVector2Array = [at, at + run]
		for part: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(line, _outline):
			_wear.draw_polyline(part, grain, 1.0)
	_draw_flap(worn)


## A tea ring set down across one side, over the paper's edge and the picture's rim, cut to
## the paper: a faint wash inside a darker rim. The side and the place along it come from
## the face, away from the dog-ear and the rubbed corner.
func _draw_stain(rng: RandomNumberGenerator, worn: float) -> void:
	var radius: float = size.x * STAIN_SIZE * (1.0 + 0.3 * worn)
	var along: float = rng.randf_range(0.35, 0.65)
	var edge: float = BannerPhoto.edge_for(size.x)
	var centres: Array[Vector2] = [
		Vector2(edge * 0.6, size.y * along),
		Vector2(size.x - edge * 0.6, size.y * along),
		Vector2(size.x * along, size.y - edge * 0.6),
	]
	var middle: Vector2 = centres[rng.randi_range(0, centres.size() - 1)]
	var ink: float = lerpf(STAIN.x, STAIN.y, worn)
	for ring: int in 2:
		var round_at: PackedVector2Array = []
		for step: int in 24:
			var wobble: float = 1.0 + rng.randf_range(-0.08, 0.08)
			var at_radius: float = radius * (1.0 - ring * 0.18) * wobble
			round_at.append(middle + Vector2.from_angle(TAU * step / 24.0) * at_radius)
		var colour: Color = Color(BowlGrime.TEA, ink * (0.55 if ring == 0 else 0.45))
		for part: PackedVector2Array in Geometry2D.intersect_polygons(round_at, _outline):
			_wear.draw_colored_polygon(part, colour)
