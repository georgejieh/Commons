class_name CampaignPaper
extends RefCounted
## Draws Campaign paper: a leaflet, a tray's empty place or a folded note. The paper is always
## yellowed, with a fold line, tea stain, foxing and a worn corner, and gets more worn with
## corruption stage (BowlGrime.wear()). Each sheet uses a fixed seed so it looks the same each
## time.

## Warm paper colour, so a leaflet never looks greyed out.
const PAPER: Color = Color("ecd7a2")
## Darker tone for an empty place's fill and a folded note's lower half.
const SHADE: Color = Color("c9b68a")
## Head band colour of a private Campaign's leaflet.
const PRIVATE_BAND: Color = Color("2b2622")
## Seed for each sheet's wear, with the sheet's index added.
const SEED: int = 7907
## Number of foxing specks at corruption stage 0 (x) and at the worst stage (y).
const FOXING: Vector2i = Vector2i(6, 40)
## Number of tea rings at corruption stage 0 (x) and at the worst stage (y).
const STAINS: Vector2i = Vector2i(1, 4)
## Corner rounding radius for each outline point from the top left, in pixels.
const CORNERS: Array[float] = [5.0, 4.0, 3.0, 3.0, 5.5]


## Returns the paper colour aged by `grime`: never white, darker as the stage deepens.
static func paper(grime: float) -> Color:
	return BowlGrime.aged(PAPER, grime)


## Returns `clean` faded by `grime`. Printing outlasts the paper it is on, so the fade is
## slight.
static func ink(clean: Color, grime: float) -> Color:
	return BowlGrime.faded(clean, grime)


## Draws a leaflet filling `rect` in `ground` colour with a head band, a fold, foxing, a tea
## stain and a dog-eared corner. `sheet_index` seeds the wear. Returns the outline.
static func leaflet(
	canvas: CanvasItem, rect: Rect2, private: bool, grime: float, sheet_index: int, ground: Color
) -> PackedVector2Array:
	var rng: RandomNumberGenerator = _rng(sheet_index)
	var body: PackedVector2Array = _worn_outline(rect, rng, grime)
	canvas.draw_colored_polygon(body, Color(ground, 1.0))
	var band_color: Color = PRIVATE_BAND if private else ScreenKit.PICKED
	var band: Rect2 = Rect2(rect.position + Vector2(4, 4), Vector2(rect.size.x - 8, 9))
	canvas.draw_rect(band, Color(ink(band_color, grime), 0.9))
	_wear(canvas, rect, rng, grime)
	canvas.draw_polyline(
		body + PackedVector2Array([body[0]]), Color(ScreenKit.PAPER_EDGE, 0.55), 1.5
	)
	return body


## Draws a scrap of paper in `ground` colour with uneven edges, for a line of writing.
static func scrap(canvas: CanvasItem, rect: Rect2, grime: float, ground: Color) -> void:
	var rng: RandomNumberGenerator = _rng(17)
	var outline: PackedVector2Array = _worn_outline(rect, rng, grime)
	canvas.draw_colored_polygon(outline, Color(ground, 1.0))
	_wear(canvas, rect, rng, grime * 0.5)
	canvas.draw_polyline(
		outline + PackedVector2Array([outline[0]]), Color(ScreenKit.PAPER_EDGE, 0.55), 1.2
	)


## Draws an empty tray place: a faint smudged outline where a leaflet would lie.
static func empty_place(canvas: CanvasItem, rect: Rect2, grime: float, sheet_index: int) -> void:
	var rng: RandomNumberGenerator = _rng(sheet_index + 50)
	var outline: PackedVector2Array = _worn_outline(rect, rng, grime)
	canvas.draw_colored_polygon(outline, Color(SHADE, 0.18 + 0.12 * grime))
	canvas.draw_polyline(
		outline + PackedVector2Array([outline[0]]),
		Color(ScreenKit.PAPER_EDGE, 0.3 + 0.2 * grime),
		1.0
	)


## Draws a note folded in half, showing the crease and its shadow.
static func note(canvas: CanvasItem, rect: Rect2, grime: float) -> void:
	var rng: RandomNumberGenerator = _rng(91)
	var body: PackedVector2Array = _worn_outline(rect, rng, grime)
	canvas.draw_colored_polygon(body, Color(paper(grime), 1.0))
	var crease: float = rect.position.y + rect.size.y * 0.45
	var shadow: Rect2 = Rect2(rect.position.x, crease, rect.size.x, rect.size.y * 0.55)
	canvas.draw_rect(shadow, Color(SHADE, 0.45))
	canvas.draw_line(
		Vector2(rect.position.x, crease),
		Vector2(rect.end.x, crease),
		Color(ScreenKit.FOLD, 1.0),
		1.5
	)
	_wear(canvas, rect, rng, grime)
	canvas.draw_polyline(
		body + PackedVector2Array([body[0]]), Color(ScreenKit.PAPER_EDGE, 0.6), 1.5
	)


## Returns the sheet's outline with slightly uneven rounded corners. The bottom right corner is
## dog-eared, more so as `grime` grows.
static func _worn_outline(
	rect: Rect2, rng: RandomNumberGenerator, grime: float
) -> PackedVector2Array:
	var jitter: float = 0.8 + 1.6 * grime
	var ear: float = 6.0 + 10.0 * grime
	var points: PackedVector2Array = [
		rect.position + _nudge(rng, jitter),
		Vector2(rect.end.x, rect.position.y) + _nudge(rng, jitter),
		Vector2(rect.end.x, rect.end.y - ear) + _nudge(rng, jitter),
		Vector2(rect.end.x - ear, rect.end.y) + _nudge(rng, jitter),
		Vector2(rect.position.x, rect.end.y) + _nudge(rng, jitter),
	]
	return ScreenKit.across(PaperCut.round_corners(points, CORNERS), rect)


## Draws a fold line, foxing specks and tea rings.
static func _wear(
	canvas: CanvasItem, rect: Rect2, rng: RandomNumberGenerator, grime: float
) -> void:
	var fold_y: float = rect.position.y + rect.size.y * rng.randf_range(0.48, 0.58)
	var fold: Color = Color(ScreenKit.FOLD, 0.25 + 0.3 * grime)
	canvas.draw_line(Vector2(rect.position.x + 2, fold_y), Vector2(rect.end.x - 2, fold_y), fold)
	var speck: Color = Color(BowlGrime.TEA, 0.25 + 0.35 * grime)
	for _spot: int in roundi(lerpf(FOXING.x, FOXING.y, grime)):
		var speck_position: Vector2 = rect.position + Vector2(rng.randf(), rng.randf()) * rect.size
		canvas.draw_circle(speck_position, rng.randf_range(0.6, 1.8), speck)
	var tea: Color = Color(BowlGrime.TEA, 0.08 + 0.16 * grime)
	for _stain: int in roundi(lerpf(STAINS.x, STAINS.y, grime)):
		var ring_center: Vector2 = rect.position + Vector2(rng.randf(), rng.randf()) * rect.size
		var radius: float = minf(rect.size.x, rect.size.y) * rng.randf_range(0.12, 0.26)
		canvas.draw_arc(ring_center, radius, 0.0, TAU, 28, tea, 2.0 + 2.0 * grime, true)


static func _nudge(rng: RandomNumberGenerator, amount: float) -> Vector2:
	return Vector2(rng.randf_range(-amount, amount), rng.randf_range(-amount, amount))


static func _rng(sheet_index: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + 131 * sheet_index
	return rng
