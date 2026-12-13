class_name EnvelopePaper
extends RefCounted
## Draws the shop envelopes: a manila Directive envelope tied with string, a brown Campaign
## envelope with a wax seal, and a newspaper Parcel tied with twine. Wear from BowlGrime.wear()
## adds folds, stains and uneven corners. `opened` (0 to 1) animates the opening.

## Colour of the Directive envelope's manila paper.
const MANILA: Color = Color("d4b373")
## Colour of the Campaign envelope's brown paper.
const KRAFT: Color = Color("9a6f42")
## Colour of the newspaper wrapping the Parcel.
const NEWSPRINT: Color = Color("d6cfb8")
## Colour of the label under the Parcel's string.
const TAG: Color = Color("e2cd9c")
## Colour of the string around the Directive envelope's buttons.
const STRING: Color = Color("efe4c8")
## Colour of the Directive envelope's card buttons.
const BUTTON: Color = Color("7d5f3c")
## Colour of the twine tying the Parcel.
const TWINE: Color = Color("9c7a44")
## Colour of the Campaign envelope's wax seal.
const WAX: Color = Color("9a1d12")
## Colour of the envelope's inside, visible as it opens.
const INSIDE: Color = Color("4a3622")
## Colour of the print on the Parcel's newspaper.
const PRINT: Color = Color("4b463c")
## Colour of seams, outlines and shadows.
const EDGE: Color = Color("3e3020")
## Base random seed for the wear marks; the envelope index is added, so each looks the same
## every time.
const SEED: int = 6143
## Flap depth as a share of the height.
const FLAP: float = 0.17
## Minimum flap depth, in pixels.
const FLAP_LEAST: float = 14.0
## Rects smaller than this, in pixels, are treated as not yet laid out and are not drawn.
const SMALLEST: float = 12.0


## Paper colour for `wrapping` at wear level `wear_amount`.
static func paper(wrapping: EnvelopeDef.Wrapping, wear_amount: float) -> Color:
	var clean: Color = MANILA
	if wrapping == EnvelopeDef.Wrapping.WAX_SEAL:
		clean = KRAFT
	elif wrapping == EnvelopeDef.Wrapping.PARCEL:
		clean = NEWSPRINT
	return BowlGrime.aged(clean, wear_amount)


## Draws one envelope or parcel filling `rect` on `canvas` and returns its outline. `index`
## seeds the wear marks and `opened` (0 to 1) is how far it is open.
static func draw(
	canvas: CanvasItem,
	rect: Rect2,
	wrapping: EnvelopeDef.Wrapping,
	wear_amount: float,
	index: int,
	opened: float = 0.0,
) -> PackedVector2Array:
	if rect.size.x < SMALLEST or rect.size.y < SMALLEST:
		return []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + 131 * index + 17 * wrapping
	var body: PackedVector2Array = _outline(rect, rng, wear_amount)
	canvas.draw_colored_polygon(body, Color(paper(wrapping, wear_amount), 1.0))
	if wrapping == EnvelopeDef.Wrapping.PARCEL:
		_newsprint(canvas, rect, rng, wear_amount)
		_grime(canvas, rect, rng, wear_amount)
		_parcel_open(canvas, rect, wear_amount, opened)
		_label(canvas, rect, wear_amount)
		_twine(canvas, rect, wear_amount, clampf(1.0 - opened * 2.0, 0.0, 1.0))
	else:
		_grime(canvas, rect, rng, wear_amount)
		var tip: Vector2 = _flap(canvas, rect, wrapping, wear_amount, opened)
		if wrapping == EnvelopeDef.Wrapping.WAX_SEAL:
			_seal(canvas, tip, rect, wear_amount, opened)
		else:
			_tie(canvas, tip, rect, wear_amount, opened)
	canvas.draw_polyline(body + PackedVector2Array([body[0]]), Color(EDGE, 0.6), 1.4)
	return body


# Draws the flap, a shallow V from the top corners that lifts as it opens. Returns the tip.
static func _flap(
	canvas: CanvasItem,
	rect: Rect2,
	wrapping: EnvelopeDef.Wrapping,
	wear_amount: float,
	opened: float
) -> Vector2:
	var depth: float = maxf(rect.size.y * FLAP, FLAP_LEAST)
	var left: Vector2 = rect.position
	var right: Vector2 = Vector2(rect.end.x, rect.position.y)
	var centre_x: float = rect.get_center().x
	var seam: Color = Color(EDGE, 0.18 + 0.12 * wear_amount)
	canvas.draw_line(Vector2(rect.position.x, rect.end.y), rect.get_center(), seam, 1.0)
	canvas.draw_line(rect.end, rect.get_center(), seam, 1.0)
	if opened > 0.0:
		var mouth: PackedVector2Array = [left, right, Vector2(centre_x, left.y + depth)]
		canvas.draw_colored_polygon(mouth, Color(BowlGrime.aged(INSIDE, wear_amount), opened))
	var tip: Vector2 = Vector2(centre_x, left.y + depth * (1.0 - 2.0 * opened))
	var shade: Color = BowlGrime.aged(
		paper(wrapping, wear_amount).darkened(0.08), wear_amount * 0.3
	)
	canvas.draw_colored_polygon(PackedVector2Array([left, right, tip]), Color(shade, 1.0))
	var edge: Color = Color(EDGE, 0.55)
	canvas.draw_polyline(PackedVector2Array([left, tip, right]), edge, 1.2)
	return tip


# Draws the wax seal on the flap tip; it splits into two halves as the envelope opens.
static func _seal(
	canvas: CanvasItem, tip: Vector2, rect: Rect2, wear_amount: float, opened: float
) -> void:
	var radius: float = clampf(rect.size.x * 0.05, 6.0, 30.0)
	var wax: Color = Color(BowlGrime.aged(WAX, wear_amount * 0.6), 1.0)
	var part: float = radius * 1.6 * opened
	var lip: Color = Color(wax.darkened(0.35), 1.0)
	for side: int in [-1, 1]:
		var at: Vector2 = tip + Vector2(side * part, part * 0.4)
		var start_angle: float = PI * 0.5 if side < 0 else -PI * 0.5
		var points: PackedVector2Array = [at]
		for step: int in 13:
			var angle: float = start_angle + PI * step / 12.0
			var wobble: float = 1.0 + 0.12 * sin(angle * 5.0 + 1.3)
			points.append(at + Vector2.from_angle(angle) * radius * wobble)
		canvas.draw_colored_polygon(points, wax)
		canvas.draw_arc(at, radius * 0.55, start_angle, start_angle + PI, 10, lip, 1.4, true)
	if opened <= 0.0:
		canvas.draw_line(tip + Vector2(0, -radius * 0.4), tip + Vector2(0, radius * 0.4), lip, 1.2)


# Draws two buttons joined by string in a figure of eight; opening unwinds the string.
static func _tie(
	canvas: CanvasItem, tip: Vector2, rect: Rect2, wear_amount: float, opened: float
) -> void:
	var radius: float = clampf(rect.size.x * 0.03, 4.5, 18.0)
	var below: Vector2 = Vector2(tip.x, rect.position.y + maxf(rect.size.y * FLAP, FLAP_LEAST))
	below.y += radius * 2.4
	var button: Color = Color(BowlGrime.aged(BUTTON, wear_amount * 0.5), 1.0)
	var string: Color = Color(BowlGrime.aged(STRING, wear_amount), 1.0)
	var wound: float = clampf(1.0 - opened * 2.0, 0.0, 1.0)
	for at: Vector2 in [tip, below]:
		canvas.draw_circle(at, radius, button)
		canvas.draw_circle(at, radius * 0.25, Color(EDGE, 0.7))
	if wound > 0.0:
		var tight: Color = Color(string, wound)
		var width: float = maxf(radius * 0.28, 1.2)
		canvas.draw_line(tip + Vector2(-radius, 0), below + Vector2(radius, 0), tight, width)
		canvas.draw_line(tip + Vector2(radius, 0), below + Vector2(-radius, 0), tight, width)
		canvas.draw_arc(tip, radius * 1.05, PI, TAU, 10, tight, width, true)
		canvas.draw_arc(below, radius * 1.05, 0.0, PI, 10, tight, width, true)
	# The loose end of the string, which gets longer as it unwinds.
	var hang: float = radius * (3.0 + 6.0 * opened)
	var end: Vector2 = below + Vector2(radius * 1.6, hang)
	var loose: PackedVector2Array = [below, below + Vector2(radius * 1.8, hang * 0.5), end]
	canvas.draw_polyline(loose, string, maxf(radius * 0.25, 1.1), true)


# Draws the newspaper print: three columns of grey lines and a dark headline bar.
static func _newsprint(
	canvas: CanvasItem, rect: Rect2, rng: RandomNumberGenerator, wear_amount: float
) -> void:
	var ink: Color = Color(BowlGrime.aged(PRINT, wear_amount * 0.4), 0.32 - 0.08 * wear_amount)
	var column: float = (rect.size.x - 16.0) / 3.0
	var step: float = maxf(rect.size.y * 0.035, 3.0)
	for index: int in 3:
		var x: float = rect.position.x + 8.0 + index * column
		var y: float = rect.position.y + 6.0 + rng.randf_range(0.0, step)
		if index == 1:
			var bar: Rect2 = Rect2(x + 2.0, y, column - 6.0, step * 1.6)
			canvas.draw_rect(bar, Color(ink, ink.a * 1.6))
			y += step * 2.6
		while y < rect.end.y - 6.0:
			var short: float = rng.randf_range(0.0, column * 0.3) if rng.randf() < 0.2 else 0.0
			canvas.draw_line(Vector2(x + 2.0, y), Vector2(x + column - 6.0 - short, y), ink, 1.0)
			y += step


# Draws the manila label under the twine.
static func _label(canvas: CanvasItem, rect: Rect2, wear_amount: float) -> void:
	var tag: Rect2 = Rect2(
		rect.position + Vector2(rect.size.x * 0.04, rect.size.y * 0.14),
		Vector2(rect.size.x * 0.92, rect.size.y * 0.5)
	)
	canvas.draw_rect(tag, Color(BowlGrime.aged(TAG, wear_amount), 1.0))
	canvas.draw_rect(tag, Color(EDGE, 0.45), false, 1.0)
	var hole: Vector2 = Vector2(tag.end.x - tag.size.y * 0.16, tag.get_center().y)
	canvas.draw_circle(hole, maxf(tag.size.y * 0.06, 2.0), Color(EDGE, 0.5))
	var speck: Color = Color(BowlGrime.TEA, 0.2 + 0.3 * wear_amount)
	canvas.draw_circle(tag.position + tag.size * Vector2(0.7, 0.75), tag.size.y * 0.12, speck)


# Draws twine around the parcel, knotted near the top right; `visibility` fades it as it is cut.
static func _twine(canvas: CanvasItem, rect: Rect2, wear_amount: float, visibility: float) -> void:
	if visibility <= 0.0:
		return
	var twine: Color = Color(BowlGrime.aged(TWINE, wear_amount * 0.6), visibility)
	var width: float = clampf(rect.size.y * 0.025, 1.6, 6.0)
	var across: float = rect.position.y + rect.size.y * 0.075
	var down: float = rect.position.x + rect.size.x * 0.84
	canvas.draw_line(Vector2(rect.position.x, across), Vector2(rect.end.x, across), twine, width)
	canvas.draw_line(Vector2(down, rect.position.y), Vector2(down, rect.end.y), twine, width)
	var knot: Vector2 = Vector2(down, across)
	var loop: float = width * 2.2
	canvas.draw_arc(knot + Vector2(-loop, 0), loop, 0.0, TAU, 12, twine, width * 0.7, true)
	canvas.draw_arc(knot + Vector2(loop, 0), loop, 0.0, TAU, 12, twine, width * 0.7, true)
	canvas.draw_circle(knot, width * 0.9, Color(twine.darkened(0.3), visibility))


# Draws the parcel tearing open across the top, with the dark inside showing above the tear.
static func _parcel_open(
	canvas: CanvasItem, rect: Rect2, wear_amount: float, opened: float
) -> void:
	if opened <= 0.0:
		return
	var fall: float = rect.size.y * 0.3 * opened
	var teeth: int = 14
	var points: PackedVector2Array = [rect.position, Vector2(rect.end.x, rect.position.y)]
	for index: int in range(teeth, -1, -1):
		var x: float = rect.position.x + rect.size.x * index / teeth
		var jag: float = (3.0 + 3.0 * wear_amount) * (1.0 if index % 2 == 0 else -1.0)
		points.append(Vector2(x, rect.position.y + fall + jag * opened))
	canvas.draw_colored_polygon(points, Color(BowlGrime.aged(INSIDE, wear_amount), opened))


# Returns the outline with uneven corners and a softened bottom right corner.
static func _outline(
	rect: Rect2, rng: RandomNumberGenerator, wear_amount: float
) -> PackedVector2Array:
	var jitter: float = 0.7 + 1.5 * wear_amount
	var soft: float = minf(5.0 + 9.0 * wear_amount, rect.size.y * 0.2)
	var points: PackedVector2Array = [
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		Vector2(rect.end.x, rect.end.y - soft),
		Vector2(rect.end.x - soft * 0.7, rect.end.y),
		Vector2(rect.position.x, rect.end.y),
	]
	for index: int in points.size():
		points[index] += Vector2(rng.randf_range(-jitter, jitter), rng.randf_range(-jitter, jitter))
	return ScreenKit.across(points, rect)


# Draws a fold, foxing, a thumb smudge and a tea ring.
static func _grime(
	canvas: CanvasItem, rect: Rect2, rng: RandomNumberGenerator, wear_amount: float
) -> void:
	var fold: Color = Color(EDGE, 0.14 + 0.2 * wear_amount)
	var across: float = rect.position.y + rect.size.y * rng.randf_range(0.55, 0.68)
	canvas.draw_line(Vector2(rect.position.x + 2, across), Vector2(rect.end.x - 2, across), fold)
	var speck: Color = Color(BowlGrime.TEA, 0.25 + 0.35 * wear_amount)
	for _spot: int in roundi(lerpf(8, 50, wear_amount)):
		var at: Vector2 = rect.position + Vector2(rng.randf(), rng.randf()) * rect.size
		canvas.draw_circle(at, rng.randf_range(0.6, 1.8), speck)
	var thumb: Vector2 = rect.position + Vector2(rng.randf_range(0.1, 0.3), 0.85) * rect.size
	canvas.draw_circle(thumb, rect.size.x * 0.08, Color(BowlGrime.TEA, 0.06 + 0.1 * wear_amount))
	var ring: Vector2 = rect.position + Vector2(rng.randf(), rng.randf_range(0.4, 0.9)) * rect.size
	var tea: Color = Color(BowlGrime.TEA, 0.07 + 0.17 * wear_amount)
	canvas.draw_arc(
		ring,
		rect.size.x * rng.randf_range(0.1, 0.18),
		0.0,
		TAU,
		28,
		tea,
		2.0 + 2.0 * wear_amount,
		true
	)
