class_name DecreePaper
extends RefCounted
## Draws a Reform's decree paper: a small printed decree on the room's paper, pinned up, never
## white. It is yellowed with a red head band printed slightly off register, two thin rules, a
## torn pin hole, folds, foxing, a tea ring and a faded office stamp. Wear increases with
## corruption stage (BowlGrime.wear()). Each sheet uses a fixed seed so it looks the same each
## time.

## Red of the head band, which is printed slightly off register.
const BAND: Color = Color("a8281a")
## Ink of the two thin rules.
const RULE: Color = Color("5a3a26")
## Colour of the pin the decree hangs by.
const PIN: Color = Color("2b2119")
## Seed for each sheet's wear, with the sheet's index added.
const SEED: int = 8231
## Number of foxing specks at corruption stage 0 (x) and at the worst stage (y).
const SPECKS: Vector2i = Vector2i(8, 46)
## Distance the band's red slips off its line, in pixels, at stage 0 (x) and the last stage (y).
const REGISTER: Vector2 = Vector2(1.0, 3.0)
## Size below which a sheet has not been laid out yet, so nothing is drawn.
const SMALLEST: float = 12.0


## Draws a decree poster filling `rect`: band, rules, pin, folds, grime and a faded stamp.
## `sheet_index` seeds the wear. Returns the outline, or empty if `rect` is too small.
static func poster(
	canvas: CanvasItem, rect: Rect2, grime: float, sheet_index: int
) -> PackedVector2Array:
	if rect.size.x < SMALLEST or rect.size.y < SMALLEST:
		return []
	var rng: RandomNumberGenerator = _rng(sheet_index)
	var body: PackedVector2Array = _outline(rect, rng, grime)
	canvas.draw_colored_polygon(body, Color(RoomKit.paper(), 1.0))
	var register_offset: float = lerpf(REGISTER.x, REGISTER.y, grime)
	var band: Rect2 = Rect2(
		rect.position + Vector2(6 + register_offset, 6),
		Vector2(rect.size.x - 12, minf(8.0, rect.size.y * 0.08))
	)
	canvas.draw_rect(band, Color(BowlGrime.aged(BAND, grime * 0.8), 0.92))
	var rule: Color = Color(BowlGrime.aged(RULE, grime * 0.5), 0.55)
	for line: int in 2:
		var y: float = band.end.y + 3.0 + line * 3.0
		canvas.draw_line(Vector2(rect.position.x + 8, y), Vector2(rect.end.x - 8, y), rule, 1.0)
	_stamp(canvas, rect, rng, grime)
	_grime(canvas, rect, rng, grime)
	_pin(canvas, Vector2(rect.get_center().x, rect.position.y + 4.0), grime)
	canvas.draw_polyline(
		body + PackedVector2Array([body[0]]), Color(ScreenKit.PAPER_EDGE, 0.6), 1.4
	)
	return body


## Draws a small slip for the rail of Reforms in force: the same paper and band in miniature,
## with no pin since a clip holds it.
static func tag(canvas: CanvasItem, rect: Rect2, grime: float, sheet_index: int) -> void:
	if rect.size.x < SMALLEST or rect.size.y < SMALLEST:
		return
	var rng: RandomNumberGenerator = _rng(sheet_index + 70)
	var body: PackedVector2Array = _outline(rect, rng, grime * 0.6, false)
	canvas.draw_colored_polygon(body, Color(RoomKit.paper(), 1.0))
	var band: Rect2 = Rect2(rect.position + Vector2(3, 3), Vector2(rect.size.x - 6, 4))
	canvas.draw_rect(band, Color(BowlGrime.aged(BAND, grime * 0.8), 0.9))
	var speck: Color = Color(BowlGrime.TEA, 0.25 + 0.35 * grime)
	for _spot: int in roundi(lerpf(3, 14, grime)):
		var speck_position: Vector2 = rect.position + Vector2(rng.randf(), rng.randf()) * rect.size
		canvas.draw_circle(speck_position, rng.randf_range(0.5, 1.3), speck)
	canvas.draw_polyline(
		body + PackedVector2Array([body[0]]), Color(ScreenKit.PAPER_EDGE, 0.55), 1.1
	)


## Returns the outline with corners slightly out of true, a torn top edge near the pin and a
## worn bottom right corner. A slip too small for the tear gets a plain top (`torn` false) so
## the outline never crosses itself.
static func _outline(
	rect: Rect2, rng: RandomNumberGenerator, grime: float, torn: bool = true
) -> PackedVector2Array:
	var jitter: float = 0.7 + 1.5 * grime
	var corner_wear: float = minf(4.0 + 8.0 * grime, rect.size.y * 0.3)
	var center_x: float = rect.get_center().x
	var points: PackedVector2Array = [rect.position]
	if torn:
		points.append(Vector2(center_x - 6.0, rect.position.y))
		points.append(Vector2(center_x - 3.0, rect.position.y + 2.0 + 2.0 * grime))
		points.append(Vector2(center_x + 2.0, rect.position.y))
	points.append(Vector2(rect.end.x, rect.position.y))
	points.append(Vector2(rect.end.x, rect.end.y - corner_wear))
	points.append(Vector2(rect.end.x - corner_wear * 0.6, rect.end.y))
	points.append(Vector2(rect.position.x, rect.end.y))
	# The tear's points are close together, so only the corners move out of true.
	for index: int in points.size():
		if torn and index >= 1 and index <= 3:
			continue
		points[index] += Vector2(rng.randf_range(-jitter, jitter), rng.randf_range(-jitter, jitter))
	return ScreenKit.across(points, rect)


## Draws a faded red stamp of an invented office, two rings and ticks, low in a corner.
static func _stamp(
	canvas: CanvasItem, rect: Rect2, rng: RandomNumberGenerator, grime: float
) -> void:
	var radius: float = minf(rect.size.x, rect.size.y) * 0.13
	var stamp_center: Vector2 = rect.end - Vector2(radius + 10.0, radius + 10.0)
	stamp_center += Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3))
	var ink: Color = Color(BowlGrime.aged(BAND, grime), 0.32 - 0.1 * grime)
	canvas.draw_arc(stamp_center, radius, 0.0, TAU, 28, ink, 2.0, true)
	canvas.draw_arc(stamp_center, radius * 0.62, 0.4, TAU - 0.6, 20, ink, 1.2, true)
	for tick: int in 7:
		var angle: float = tick * TAU / 7.0 + rng.randf_range(-0.1, 0.1)
		var tick_start: Vector2 = stamp_center + Vector2.from_angle(angle) * radius * 0.25
		canvas.draw_line(
			tick_start, stamp_center + Vector2.from_angle(angle) * radius * 0.5, ink, 1.0
		)


## Draws folds across and down, foxing specks, a thumb smudge and a tea ring.
static func _grime(
	canvas: CanvasItem, rect: Rect2, rng: RandomNumberGenerator, grime: float
) -> void:
	var fold: Color = Color(ScreenKit.FOLD, 0.22 + 0.3 * grime)
	var across: float = rect.position.y + rect.size.y * rng.randf_range(0.46, 0.56)
	canvas.draw_line(Vector2(rect.position.x + 2, across), Vector2(rect.end.x - 2, across), fold)
	var down: float = rect.position.x + rect.size.x * rng.randf_range(0.45, 0.55)
	canvas.draw_line(Vector2(down, rect.position.y + 3), Vector2(down, rect.end.y - 3), fold)
	var speck: Color = Color(BowlGrime.TEA, 0.25 + 0.35 * grime)
	for _spot: int in roundi(lerpf(SPECKS.x, SPECKS.y, grime)):
		var speck_position: Vector2 = rect.position + Vector2(rng.randf(), rng.randf()) * rect.size
		canvas.draw_circle(speck_position, rng.randf_range(0.6, 1.7), speck)
	var thumb: Vector2 = rect.position + Vector2(rng.randf_range(0.15, 0.4), 0.82) * rect.size
	var smudge: Color = Color(BowlGrime.TEA, 0.05 + 0.1 * grime)
	canvas.draw_circle(thumb, rect.size.x * 0.1, smudge)
	var ring: Vector2 = rect.position + Vector2(rng.randf(), rng.randf_range(0.3, 0.9)) * rect.size
	var tea: Color = Color(BowlGrime.TEA, 0.07 + 0.17 * grime)
	canvas.draw_arc(
		ring, rect.size.x * rng.randf_range(0.12, 0.2), 0.0, TAU, 28, tea, 2.0 + 2.0 * grime, true
	)


## Draws a drawing pin's dark head and the small tear it made, at `pin_center`.
static func _pin(canvas: CanvasItem, pin_center: Vector2, grime: float) -> void:
	canvas.draw_circle(pin_center + Vector2(0.8, 1.2), 3.4, Color(PIN, 0.25))
	canvas.draw_circle(pin_center, 3.0, Color(BowlGrime.aged(PIN, grime * 0.3), 1.0))
	canvas.draw_line(
		pin_center,
		pin_center + Vector2(1.5, 4.0 + 3.0 * grime),
		Color(ScreenKit.PAPER_EDGE, 0.5),
		1.0
	)


static func _rng(sheet_index: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + 131 * sheet_index
	return rng
