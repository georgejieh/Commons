class_name PaperTicket
extends RefCounted
## Draws a ration-ticket stub with notched ends and a perforation, yellowed and stained, with
## more wear as BowlGrime.wear() rises. Each ticket uses a fixed seed, so it looks the same
## every time.

## Base paper colour; warm so a row of tickets never looks grey.
const PAPER: Color = Color("ecd29a")
## Base random seed; the ticket's index is added so each ticket looks the same every time.
const SEED: int = 6143
## Depth of the notch at each end of the stub, in pixels.
const NOTCH: float = 5.0
## Number of foxing specks: x with no wear, y at full wear.
const SPECKS: Vector2i = Vector2i(4, 26)
## Opacity of the empty part of a meter band.
const CHANNEL_ALPHA: float = 0.18


## Paper colour at wear level `wear_amount`; darker and duller as wear rises.
static func paper(wear_amount: float) -> Color:
	return PAPER.lerp(BowlGrime.BONE, 0.2 * wear_amount).darkened(0.02 + 0.15 * wear_amount)


## Draws the ticket filling `rect` with a `band` colour strip down its left end. `fill` is
## the inked share of the band from the bottom: 1 is all of it, less than 1 leaves a faint
## empty channel above, and a negative value draws no band. `index` seeds the wear marks.
static func draw(
	canvas: CanvasItem, rect: Rect2, wear_amount: float, index: int, band: Color, fill: float = 1.0
) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + 97 * index
	var body: PackedVector2Array = _outline(rect, rng, wear_amount)
	canvas.draw_colored_polygon(body, Color(paper(wear_amount), 1.0))
	if fill >= 0.0:
		_band(canvas, rect, wear_amount, band, minf(fill, 1.0))
	_perforate(canvas, rect, wear_amount)
	_grime(canvas, rect, rng, wear_amount)
	canvas.draw_polyline(
		body + PackedVector2Array([body[0]]), Color(ScreenKit.PAPER_EDGE, 0.6), 1.2
	)


# Draws the band down the left end, inked from the bottom up to `fill`.
static func _band(
	canvas: CanvasItem, rect: Rect2, wear_amount: float, band: Color, fill: float
) -> void:
	var strip: Rect2 = Rect2(rect.position + Vector2(3, 4), Vector2(5, rect.size.y - 8))
	var ink: Color = BowlGrime.aged(band, wear_amount * 0.8)
	if fill < 1.0:
		canvas.draw_rect(strip, Color(ink, CHANNEL_ALPHA))
		canvas.draw_rect(strip, Color(ink, 0.85), false, 1.0)
	var inked: float = strip.size.y * fill
	var full: Rect2 = Rect2(strip.position + Vector2(0, strip.size.y - inked), Vector2(5, inked))
	canvas.draw_rect(full, Color(ink, 0.85))


# Returns the outline: uneven corners, a notch at each end and a rounded top right corner.
static func _outline(
	rect: Rect2, rng: RandomNumberGenerator, wear_amount: float
) -> PackedVector2Array:
	# Under a third of the notch depth so the notches never cross at high wear.
	var jitter: float = minf(0.6 + 1.4 * wear_amount, NOTCH * 0.3)
	var mid_y: float = rect.position.y + rect.size.y / 2.0
	var thumb: float = 3.0 + 6.0 * wear_amount
	var points: PackedVector2Array = [
		rect.position,
		Vector2(rect.end.x - thumb, rect.position.y),
		Vector2(rect.end.x, rect.position.y + thumb),
		Vector2(rect.end.x, mid_y - NOTCH),
		Vector2(rect.end.x - NOTCH, mid_y),
		Vector2(rect.end.x, mid_y + NOTCH),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
		Vector2(rect.position.x, mid_y + NOTCH),
		Vector2(rect.position.x + NOTCH, mid_y),
		Vector2(rect.position.x, mid_y - NOTCH),
	]
	for index: int in points.size():
		points[index] += Vector2(rng.randf_range(-jitter, jitter), rng.randf_range(-jitter, jitter))
	return points


# Draws a line of holes across the stub where it tears off.
static func _perforate(canvas: CanvasItem, rect: Rect2, wear_amount: float) -> void:
	var y: float = rect.end.y - minf(14.0, rect.size.y * 0.22)
	var hole: Color = Color(ScreenKit.WORN_PRINT, 0.35 + 0.3 * wear_amount)
	var x: float = rect.position.x + 10.0
	while x < rect.end.x - 6.0:
		canvas.draw_circle(Vector2(x, y), 0.9, hole)
		x += 5.0


# Draws foxing specks, a thumbprint smudge and, at high wear, a tea ring.
static func _grime(
	canvas: CanvasItem, rect: Rect2, rng: RandomNumberGenerator, wear_amount: float
) -> void:
	var speck: Color = Color(BowlGrime.TEA, 0.25 + 0.35 * wear_amount)
	for _spot: int in roundi(lerpf(SPECKS.x, SPECKS.y, wear_amount)):
		var at: Vector2 = rect.position + Vector2(rng.randf(), rng.randf()) * rect.size
		canvas.draw_circle(at, rng.randf_range(0.5, 1.4), speck)
	var thumb: Vector2 = rect.position + Vector2(rng.randf_range(0.3, 0.8), 0.75) * rect.size
	canvas.draw_circle(thumb, rect.size.x * 0.16, Color(BowlGrime.TEA, 0.05 + 0.1 * wear_amount))
	if wear_amount > 0.5:
		var ring: Vector2 = rect.position + Vector2(rng.randf(), rng.randf()) * rect.size
		var tea: Color = Color(BowlGrime.TEA, 0.2 * wear_amount)
		canvas.draw_arc(ring, rect.size.x * 0.3, 0.0, TAU, 20, tea, 1.5 + wear_amount, true)
