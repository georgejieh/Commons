class_name BannerPhoto
extends Control
## A villager's face on a banner, as it is on the seat card: a printed photograph, the
## portrait inside an edge of the card's old paper all round (fix 19: a bare square of the
## portrait's art let its red sun run into the red band, and in grayscale the sun read as a
## bite out of the picture). The edge is a share of the photograph's side, so it scales
## with it. Nothing in the village is new (art/STYLE.md): at stage 0 the edge wanders a
## little in off true, one corner is thumbed round, the print is rubbed thin at another
## and grain and foxing lie over the paper, and each stage wanders, thumbs, rubs and
## fouls it further (BowlGrime.wear()). The outline it draws is its painted edge, which the
## banner centres it by.

## The paper edge round the picture, as a share of the photograph's side: 4 px on a
## cut-in's.
const EDGE: float = 4.0 / 180.0
## How far the edge wanders in off true at stage 0 (x) and at the last stage (y), in px.
const WANDER: Vector2 = Vector2(0.5, 1.6)
## Between the points the edge wanders at, in pixels.
const EDGE_STEP: float = 6.0
## How far the thumbed corner is worn round, as a share of the side, at stage 0 and the last.
const THUMB: Vector2 = Vector2(0.03, 0.07)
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


## The paper's outline: square, the top right corner thumbed round, every point wandering
## a little in off true, a point every EDGE_STEP pixels.
func _worn_outline() -> PackedVector2Array:
	var worn: float = BowlGrime.wear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + _salt
	var thumb: float = size.x * lerpf(THUMB.x, THUMB.y, worn)
	var corners: PackedVector2Array = [Vector2.ZERO, Vector2(size.x - thumb, 0.0)]
	for step: int in range(1, 4):
		var angle: float = -PI / 2.0 + PI / 2.0 * step / 4.0
		corners.append(Vector2(size.x - thumb, thumb) + Vector2.from_angle(angle) * thumb)
	corners.append_array([Vector2(size.x, thumb), size, Vector2(0.0, size.y)])
	var wander: float = lerpf(WANDER.x, WANDER.y, worn)
	var middle: Vector2 = size / 2.0
	var made: PackedVector2Array = []
	for index: int in corners.size():
		var from: Vector2 = corners[index]
		var to: Vector2 = corners[(index + 1) % corners.size()]
		var steps: int = maxi(ceili(from.distance_to(to) / EDGE_STEP), 1)
		for step: int in steps:
			var at: Vector2 = from.lerp(to, float(step) / steps)
			made.append(at + (middle - at).normalized() * rng.randf_range(0.0, wander))
	return made


## Over the picture and its paper: the print rubbed thin toward the bottom left corner,
## where a thumb holds it, and grain and foxing, more as the stage wears it, all of it on
## the paper and never past its edge.
func _draw_wear() -> void:
	if _outline.size() < 3:
		return
	var worn: float = BowlGrime.wear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + _salt + 1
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
		if at.x > size.x - size.x * THUMB.y and at.y < size.x * THUMB.y:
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
