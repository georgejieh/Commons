class_name OfficeStamp
extends RefCounted
## Draws the brigade office's rubber stamps in two styles: a band (pale word on a solid ink
## block) and an open box (ruled box with ink word on bare paper), distinguishable in
## grayscale. Stamps are imperfect: the edge wanders and has bites, the ink has streaks and
## gaps, increasingly with BowlGrime.wear(), but the word stays readable.

## Width of the rule inside a band and of the open stamp's box, in pixels.
const RULE: float = 2.0
## Number of ink gaps at no wear (x) and maximum wear (y).
const GAPS: Vector2i = Vector2i(3, 10)
## Opacity of paper showing through the ink.
const BARE: float = 0.75
## Edge wander at no wear (x) and maximum wear (y), in pixels.
const WANDER: Vector2 = Vector2(0.5, 1.3)
## Distance between edge wander points, in pixels.
const EDGE_STEP: float = 4.0
## Number of bites out of a stamp's edge at no wear (x) and maximum wear (y).
const BITES: Vector2i = Vector2i(2, 6)
## Number of thin-ink streaks at no wear (x) and maximum wear (y).
const STREAKS: Vector2i = Vector2i(2, 5)
## Opacity of paper showing along a streak.
const STREAK: float = 0.3
## Number of breaks in the open stamp's box at no wear (x) and maximum wear (y).
const BREAKS: Vector2i = Vector2i(1, 4)
## Number of bare patches in a band at no wear (x) and maximum wear (y).
const PATCHES: Vector2i = Vector2i(2, 6)
## Patch radius at no wear (x) and maximum wear (y), in pixels.
const PATCH: Vector2 = Vector2(2.2, 3.6)
## Depth of a bite's centre into the band as a fraction of its radius, so it cuts into the
## ink.
const BITE_IN: float = 0.6


## Draws `word` at `type_size` in paper colour on a solid ink band centred on `center`,
## rotated by `tilt`, with `pad` around the word. `seed_value` seeds the rubber failures.
## Returns the band's rect around its own centre.
static func band(
	canvas: CanvasItem,
	center: Vector2,
	tilt: float,
	word: String,
	type_size: int,
	ink: Color,
	pad: Vector2,
	seed_value: int
) -> Rect2:
	var box: Rect2 = _box(word, type_size, pad)
	var rng: RandomNumberGenerator = _wear(seed_value)
	var wear_amount: float = BowlGrime.wear()
	canvas.draw_set_transform(center, tilt)
	canvas.draw_colored_polygon(_rough(box, rng, wear_amount), ink)
	var inner: PackedVector2Array = _rough(box.grow(-RULE * 1.5), rng, wear_amount)
	inner.append(inner[0])
	canvas.draw_polyline(inner, Color(ScreenKit.PAPER, 0.8), RULE, true)
	_word(canvas, box, word, type_size, ScreenKit.PAPER)
	_failed(canvas, box, rng, wear_amount)
	_patches(canvas, box, rng, wear_amount)
	canvas.draw_set_transform(Vector2.ZERO, 0.0)
	return box


## Draws `word` at `type_size` in ink inside a ruled box centred on `center`, rotated by
## `tilt`, with `pad` around the word; lighter than a band. `seed_value` seeds the rubber
## failures. Returns the box's rect around its own centre.
static func open(
	canvas: CanvasItem,
	center: Vector2,
	tilt: float,
	word: String,
	type_size: int,
	ink: Color,
	pad: Vector2,
	seed_value: int
) -> Rect2:
	var box: Rect2 = _box(word, type_size, pad)
	var rng: RandomNumberGenerator = _wear(seed_value)
	var wear_amount: float = BowlGrime.wear()
	canvas.draw_set_transform(center, tilt)
	var rule: PackedVector2Array = _rough(box.grow(-RULE / 2.0), rng, wear_amount)
	rule.append(rule[0])
	var breaks: Array[int] = []
	for _break: int in roundi(lerpf(BREAKS.x, BREAKS.y, wear_amount)):
		breaks.append(rng.randi_range(0, rule.size() - 2))
	for segment: int in rule.size() - 1:
		if not breaks.has(segment):
			canvas.draw_line(rule[segment], rule[segment + 1], ink, RULE, true)
	_word(canvas, box, word, type_size, ink)
	_failed(canvas, box, rng, wear_amount)
	canvas.draw_set_transform(Vector2.ZERO, 0.0)
	return box


## Size of a stamp's box for `word` at `type_size` with `pad`, before rotation.
static func band_size(word: String, type_size: int, pad: Vector2) -> Vector2:
	return _box(word, type_size, pad).size


## `clean` ink colour faded by the current wear.
static func inked(clean: Color) -> Color:
	return BowlGrime.faded(clean, BowlGrime.wear())


static func _box(word: String, type_size: int, pad: Vector2) -> Rect2:
	var font: Font = ScreenKit.DISPLAY_BOLD
	var text_size: Vector2 = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, type_size)
	return Rect2(-text_size / 2.0, text_size).grow_individual(pad.x, pad.y, pad.x, pad.y)


static func _wear(seed_value: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


static func _word(
	canvas: CanvasItem, box: Rect2, word: String, type_size: int, colour: Color
) -> void:
	var font: Font = ScreenKit.DISPLAY_BOLD
	var text_size: Vector2 = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, type_size)
	var baseline: Vector2 = Vector2(
		-text_size.x / 2.0, font.get_ascent(type_size) - text_size.y / 2.0
	)
	baseline += box.get_center()
	canvas.draw_string(font, baseline, word, HORIZONTAL_ALIGNMENT_LEFT, -1, type_size, colour)


## Outline of `box` with edges wandering inward, one point every EDGE_STEP pixels, never
## outside the box.
static func _rough(
	box: Rect2, rng: RandomNumberGenerator, wear_amount: float
) -> PackedVector2Array:
	var wander: float = lerpf(WANDER.x, WANDER.y, wear_amount)
	var corners: Array[Vector2] = [
		box.position,
		Vector2(box.end.x, box.position.y),
		box.end,
		Vector2(box.position.x, box.end.y)
	]
	var points: PackedVector2Array = []
	for side: int in corners.size():
		var corner_start: Vector2 = corners[side]
		var corner_end: Vector2 = corners[(side + 1) % corners.size()]
		var along: Vector2 = (corner_end - corner_start).normalized()
		# The corners run clockwise, so the box interior is on the right of the direction.
		var inward: Vector2 = Vector2(-along.y, along.x)
		var steps: int = maxi(ceili(corner_start.distance_to(corner_end) / EDGE_STEP), 1)
		for step: int in steps:
			var point: Vector2 = corner_start.lerp(corner_end, float(step) / steps)
			points.append(point + inward * rng.randf_range(0.0, wander))
	return points


## Draws the rubber failures on a stamp in `box`: bites out of the edge, thin-ink streaks and
## bare paper gaps, more with wear.
static func _failed(
	canvas: CanvasItem, box: Rect2, rng: RandomNumberGenerator, wear_amount: float
) -> void:
	var paper: Color = BowlGrime.aged(ScreenKit.PAPER, wear_amount)
	var half: Vector2 = box.size / 2.0
	var middle: Vector2 = box.get_center()
	for _bite: int in roundi(lerpf(BITES.x, BITES.y, wear_amount)):
		var edge_sign: float = -1.0 if rng.randf() < 0.5 else 1.0
		var along: float = rng.randf_range(-1.0, 1.0)
		var reach: float = rng.randf_range(1.0, 1.8 + wear_amount)
		# Most bites are on the long sides, where there is most edge to nick.
		var offset_from_centre: Vector2 = (
			Vector2(along * half.x, edge_sign * (half.y - reach * BITE_IN))
			if rng.randf() < 0.7
			else Vector2(edge_sign * (half.x - reach * BITE_IN), along * half.y)
		)
		canvas.draw_circle(middle + offset_from_centre, reach, Color(paper, BARE))
	for _streak: int in roundi(lerpf(STREAKS.x, STREAKS.y, wear_amount)):
		var y: float = middle.y + rng.randf_range(-0.8, 0.8) * half.y
		var streak_start: float = middle.x + rng.randf_range(-1.0, 0.2) * half.x
		var streak_end: float = minf(streak_start + rng.randf_range(0.3, 1.0) * half.x, box.end.x)
		var thin: Color = Color(paper, STREAK * rng.randf_range(0.5, 1.0))
		canvas.draw_line(
			Vector2(streak_start, y), Vector2(streak_end, y), thin, rng.randf_range(1.0, 2.0)
		)
	for _gap: int in roundi(lerpf(GAPS.x, GAPS.y, wear_amount)):
		var offset_from_centre: Vector2 = (
			Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * half
		)
		canvas.draw_circle(
			middle + offset_from_centre,
			rng.randf_range(0.6, 1.2 + wear_amount * 0.8),
			Color(paper, BARE)
		)


## Draws bare-paper patches (each a few overlapping blots) inside a band, more and larger
## with wear.
static func _patches(
	canvas: CanvasItem, box: Rect2, rng: RandomNumberGenerator, wear_amount: float
) -> void:
	var paper: Color = Color(BowlGrime.aged(ScreenKit.PAPER, wear_amount), BARE)
	var reach: float = lerpf(PATCH.x, PATCH.y, wear_amount)
	var inside: Rect2 = box.grow(-reach)
	for _patch: int in roundi(lerpf(PATCHES.x, PATCHES.y, wear_amount)):
		var centre: Vector2 = inside.position + Vector2(rng.randf(), rng.randf()) * inside.size
		for _blot: int in 3:
			var blot_offset: Vector2 = Vector2(
				rng.randf_range(-1.0, 1.0), rng.randf_range(-0.6, 0.6)
			)
			canvas.draw_circle(
				centre + blot_offset * reach, reach * rng.randf_range(0.4, 0.75), paper
			)
