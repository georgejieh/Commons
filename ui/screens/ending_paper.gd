class_name EndingPaper
extends PanelContainer
## Aged paper sheet an ending is printed on, with a double frame, corner marks and stains
## that grow with corruption. It is drawn from a fixed seed, so it looks the same every time.

## Colour of the tea rings and blotches.
const TEA: Color = Color("6b4a24")
## Random seed for the stains and the frame's breaks.
const SEED: int = 7703
## Inset of the outer rule from the paper's edge, in pixels.
const OUTER: float = 18.0
## Inset of the inner rule from the paper's edge, in pixels.
const INNER: float = 26.0
## Length of each arm of a corner mark, in pixels.
const CORNER: float = 22.0
## Number of line pieces per side of the outer rule.
const SEGMENTS: int = 24
## Share of the outer rule's pieces missing at full wear.
const BREAK: float = 0.3
## Width of the band along the edges that holds the heavy stains, as a share of the short side.
const EDGE_BAND: float = 0.1
## Number of tea rings: x at corruption stage 0, y at the worst stage.
const RINGS: Vector2i = Vector2i(2, 6)
## Number of tea blotches: x at corruption stage 0, y at the worst stage.
const BLOTCHES: Vector2i = Vector2i(6, 22)
## Number of foxing specks: x at corruption stage 0, y at the worst stage.
const SPECKS: Vector2i = Vector2i(40, 220)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", ScreenKit.paper_style(48))


func _draw() -> void:
	var wear_amount: float = BowlGrime.wear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED
	_stains(rng, wear_amount)
	_frame(wear_amount)


func _frame(wear_amount: float) -> void:
	var ink: Color = Color(
		BowlGrime.faded(ScreenKit.ENDING_INK, wear_amount), 0.7 - 0.25 * wear_amount
	)
	var outer: Rect2 = Rect2(Vector2(1.5, -1.0), size).grow(-OUTER)
	var inner: Rect2 = Rect2(Vector2.ZERO, size).grow(-INNER)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + 1
	var points: Array[Vector2] = _corners(outer)
	for side: int in points.size():
		var from: Vector2 = points[side]
		var to: Vector2 = points[(side + 1) % points.size()]
		for piece: int in SEGMENTS:
			if rng.randf() < BREAK * wear_amount:
				continue
			var start: Vector2 = from.lerp(to, float(piece) / SEGMENTS)
			var end: Vector2 = from.lerp(to, float(piece + 1) / SEGMENTS)
			draw_line(start, end, ink, 3.0)
	draw_rect(inner, Color(ink, ink.a * 0.7), false, 1.5)
	for corner: Vector2 in _corners(inner):
		var toward: Vector2 = (inner.get_center() - corner).sign()
		var mark: Rect2 = Rect2(corner + toward * 6.0 - Vector2.ONE * 4.0, Vector2.ONE * 8.0)
		draw_rect(mark, ink)
		draw_line(corner, corner + Vector2(toward.x * CORNER, 0), ink, 2.0)
		draw_line(corner, corner + Vector2(0, toward.y * CORNER), ink, 2.0)


static func _corners(box: Rect2) -> Array[Vector2]:
	return [
		box.position,
		Vector2(box.end.x, box.position.y),
		box.end,
		Vector2(box.position.x, box.end.y)
	]


func _stains(rng: RandomNumberGenerator, wear_amount: float) -> void:
	var band: float = minf(size.x, size.y) * EDGE_BAND
	for _ring: int in _count(RINGS, wear_amount):
		var at: Vector2 = _near_edge(rng, band)
		var radius: float = rng.randf_range(30.0, 70.0)
		var tea: Color = Color(TEA, 0.06 + 0.12 * wear_amount)
		draw_arc(at, radius, rng.randf() * TAU, rng.randf() * TAU + 4.5, 48, tea, 3.0, true)
	for _blotch: int in _count(BLOTCHES, wear_amount):
		var spot: Vector2 = _near_edge(rng, band)
		var reach: float = rng.randf_range(14.0, 46.0) * (0.7 + wear_amount)
		var wash: Color = Color(TEA, 0.04 + 0.08 * wear_amount)
		draw_circle(spot, reach, wash)
		draw_circle(spot + Vector2(reach * 0.4, -reach * 0.3), reach * 0.6, wash)
	for _speck: int in _count(SPECKS, wear_amount):
		var at: Vector2 = Vector2(rng.randf() * size.x, rng.randf() * size.y)
		draw_circle(at, rng.randf_range(0.6, 1.8), Color(BowlGrime.CRACK, 0.1 + 0.2 * wear_amount))
	var torn: float = clampf((wear_amount - 0.6) / 0.4, 0.0, 1.0)
	if torn > 0.0:
		var reach: float = 90.0 * torn
		var corner: PackedVector2Array = [
			Vector2(size.x, size.y - reach),
			Vector2(size.x, size.y),
			Vector2(size.x - reach, size.y)
		]
		draw_colored_polygon(corner, Color(0.05, 0.03, 0.02, 0.85))
		var dried: Color = Color(BowlGrime.DRIED, 0.18 * torn)
		draw_arc(Vector2(size.x * 0.12, size.y * 0.85), 54.0, 0.4, TAU * 0.8, 40, dried, 6.0, true)


func _near_edge(rng: RandomNumberGenerator, band: float) -> Vector2:
	var at: Vector2 = Vector2(rng.randf() * size.x, rng.randf() * size.y)
	match rng.randi_range(0, 3):
		0:
			at.x = rng.randf() * band
		1:
			at.x = size.x - rng.randf() * band
		2:
			at.y = rng.randf() * band
		_:
			at.y = size.y - rng.randf() * band
	return at


static func _count(span: Vector2i, wear_amount: float) -> int:
	return roundi(lerpf(span.x, span.y, wear_amount))
