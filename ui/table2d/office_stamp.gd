class_name OfficeStamp
extends RefCounted
## The brigade office's stamps, drawn from one source, in two impressions. The heavy one is
## a word in pale letters in a solid band of ink, as Confiscation strikes a Cadre (ADR 0023)
## and the office marks a household starving or for reeducation (ADR 0048); the open one is
## a ruled box with the word in ink on the bare paper, as it marks a household hungry, so
## the two part by their weight in grayscale without being read. The rubber never prints
## whole: its edge wanders off true and is bitten where the rubber is nicked, the ink lies
## thinner in streaks, and paper shows through where it did not take, a little at stage 0
## and more with every stage (BowlGrime.wear()); the ink fades a little, never so far that
## the word stops reading. Nothing the office stamps is a clean box.

## The width of the rule cut inside a band, and of the open stamp's ruled box, in pixels.
const RULE: float = 2.0
## Where the ink did not take, at stage 0 (x) and at the last stage (y).
const GAPS: Vector2i = Vector2i(3, 10)
## The paper showing through the ink.
const BARE: float = 0.75
## How far a stamp's edge wanders off true, at stage 0 (x) and at the last stage (y), in
## pixels.
const WANDER: Vector2 = Vector2(0.5, 1.3)
## Between the points an edge wanders at, in pixels.
const EDGE_STEP: float = 4.0
## Bites out of a stamp's edge where the rubber is nicked, at stage 0 and at the last stage.
const BITES: Vector2i = Vector2i(2, 6)
## Streaks of thinner ink across a stamp, at stage 0 and at the last stage.
const STREAKS: Vector2i = Vector2i(2, 5)
## How much of the paper shows along a streak.
const STREAK: float = 0.3
## Breaks in the open stamp's ruled box, at stage 0 and at the last stage.
const BREAKS: Vector2i = Vector2i(1, 4)
## Patches of a band where the ink did not take at all, at stage 0 and at the last stage:
## a band is a block of ink, and a block shows its missing patches, as a nick in its edge
## off the band's paper does not.
const PATCHES: Vector2i = Vector2i(2, 6)
## A patch's reach at stage 0 (x) and at the last stage (y), in pixels.
const PATCH: Vector2 = Vector2(2.2, 3.6)
## How far into the band a bite's middle stands, as a share of its reach, so it takes a
## notch out of the ink and not only out of the paper beside it.
const BITE_IN: float = 0.6


## Stamps word in type_size type in a solid band of ink about center, turned by tilt, its
## word in the paper's colour, pad clear of the band's edges. which seeds where the rubber
## failed. Returns the band about its own middle.
static func band(
	canvas: CanvasItem,
	center: Vector2,
	tilt: float,
	word: String,
	type_size: int,
	ink: Color,
	pad: Vector2,
	which: int
) -> Rect2:
	var box: Rect2 = _box(word, type_size, pad)
	var rng: RandomNumberGenerator = _wear(which)
	var worn: float = BowlGrime.wear()
	canvas.draw_set_transform(center, tilt)
	canvas.draw_colored_polygon(_rough(box, rng, worn), ink)
	var inner: PackedVector2Array = _rough(box.grow(-RULE * 1.5), rng, worn)
	inner.append(inner[0])
	canvas.draw_polyline(inner, Color(ScreenKit.PAPER, 0.8), RULE, true)
	_word(canvas, box, word, type_size, ScreenKit.PAPER)
	_failed(canvas, box, rng, worn)
	_patches(canvas, box, rng, worn)
	canvas.draw_set_transform(Vector2.ZERO, 0.0)
	return box


## Stamps word in type_size type in ink on the bare paper about center, in a ruled box
## pad clear of it, turned by tilt: the office's open impression, lighter than a band.
## which seeds where the rubber failed. Returns the box about its own middle.
static func open(
	canvas: CanvasItem,
	center: Vector2,
	tilt: float,
	word: String,
	type_size: int,
	ink: Color,
	pad: Vector2,
	which: int
) -> Rect2:
	var box: Rect2 = _box(word, type_size, pad)
	var rng: RandomNumberGenerator = _wear(which)
	var worn: float = BowlGrime.wear()
	canvas.draw_set_transform(center, tilt)
	var rule: PackedVector2Array = _rough(box.grow(-RULE / 2.0), rng, worn)
	rule.append(rule[0])
	var breaks: Array[int] = []
	for _break: int in roundi(lerpf(BREAKS.x, BREAKS.y, worn)):
		breaks.append(rng.randi_range(0, rule.size() - 2))
	for at: int in rule.size() - 1:
		if not breaks.has(at):
			canvas.draw_line(rule[at], rule[at + 1], ink, RULE, true)
	_word(canvas, box, word, type_size, ink)
	_failed(canvas, box, rng, worn)
	canvas.draw_set_transform(Vector2.ZERO, 0.0)
	return box


## Size of a stamp's box for word at type_size with pad, before it is turned, its edge's
## wander and bites inside it.
static func band_size(word: String, type_size: int, pad: Vector2) -> Vector2:
	return _box(word, type_size, pad).size


## The office's ink as handled: faded a little with the stage.
static func inked(clean: Color) -> Color:
	return BowlGrime.faded(clean, BowlGrime.wear())


static func _box(word: String, type_size: int, pad: Vector2) -> Rect2:
	var font: Font = ScreenKit.DISPLAY_BOLD
	var wide: Vector2 = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, type_size)
	return Rect2(-wide / 2.0, wide).grow_individual(pad.x, pad.y, pad.x, pad.y)


static func _wear(which: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = which
	return rng


static func _word(
	canvas: CanvasItem, box: Rect2, word: String, type_size: int, colour: Color
) -> void:
	var font: Font = ScreenKit.DISPLAY_BOLD
	var wide: Vector2 = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, type_size)
	var baseline: Vector2 = Vector2(-wide.x / 2.0, font.get_ascent(type_size) - wide.y / 2.0)
	baseline += box.get_center()
	canvas.draw_string(font, baseline, word, HORIZONTAL_ALIGNMENT_LEFT, -1, type_size, colour)


## box's outline with its edges wandering off true, a point every EDGE_STEP pixels, never
## out past the box.
static func _rough(box: Rect2, rng: RandomNumberGenerator, worn: float) -> PackedVector2Array:
	var wander: float = lerpf(WANDER.x, WANDER.y, worn)
	var corners: Array[Vector2] = [
		box.position,
		Vector2(box.end.x, box.position.y),
		box.end,
		Vector2(box.position.x, box.end.y)
	]
	var made: PackedVector2Array = []
	for side: int in corners.size():
		var from: Vector2 = corners[side]
		var to: Vector2 = corners[(side + 1) % corners.size()]
		var along: Vector2 = (to - from).normalized()
		# Clockwise round the box, so the inside is to the right of the way along.
		var inward: Vector2 = Vector2(-along.y, along.x)
		var steps: int = maxi(ceili(from.distance_to(to) / EDGE_STEP), 1)
		for step: int in steps:
			var at: Vector2 = from.lerp(to, float(step) / steps)
			made.append(at + inward * rng.randf_range(0.0, wander))
	return made


## Where the rubber failed on a stamp in box: bites out of its edge, streaks of thinner ink
## across it and paper through its ink, more of each as the stage wears it.
static func _failed(
	canvas: CanvasItem, box: Rect2, rng: RandomNumberGenerator, worn: float
) -> void:
	var paper: Color = BowlGrime.aged(ScreenKit.PAPER, worn)
	var half: Vector2 = box.size / 2.0
	var middle: Vector2 = box.get_center()
	for _bite: int in roundi(lerpf(BITES.x, BITES.y, worn)):
		var near: float = -1.0 if rng.randf() < 0.5 else 1.0
		var along: float = rng.randf_range(-1.0, 1.0)
		var reach: float = rng.randf_range(1.0, 1.8 + worn)
		# Most bites are on the long sides, where there is most edge to nick.
		var at: Vector2 = (
			Vector2(along * half.x, near * (half.y - reach * BITE_IN))
			if rng.randf() < 0.7
			else Vector2(near * (half.x - reach * BITE_IN), along * half.y)
		)
		canvas.draw_circle(middle + at, reach, Color(paper, BARE))
	for _streak: int in roundi(lerpf(STREAKS.x, STREAKS.y, worn)):
		var y: float = middle.y + rng.randf_range(-0.8, 0.8) * half.y
		var from: float = middle.x + rng.randf_range(-1.0, 0.2) * half.x
		var to: float = minf(from + rng.randf_range(0.3, 1.0) * half.x, box.end.x)
		var thin: Color = Color(paper, STREAK * rng.randf_range(0.5, 1.0))
		canvas.draw_line(Vector2(from, y), Vector2(to, y), thin, rng.randf_range(1.0, 2.0))
	for _gap: int in roundi(lerpf(GAPS.x, GAPS.y, worn)):
		var at: Vector2 = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * half
		canvas.draw_circle(middle + at, rng.randf_range(0.6, 1.2 + worn * 0.8), Color(paper, BARE))


## Patches of a band where the ink did not take: each a few overlapping blots of the paper
## inside the band, more and wider as the stage wears the rubber.
static func _patches(
	canvas: CanvasItem, box: Rect2, rng: RandomNumberGenerator, worn: float
) -> void:
	var paper: Color = Color(BowlGrime.aged(ScreenKit.PAPER, worn), BARE)
	var reach: float = lerpf(PATCH.x, PATCH.y, worn)
	var inside: Rect2 = box.grow(-reach)
	for _patch: int in roundi(lerpf(PATCHES.x, PATCHES.y, worn)):
		var at: Vector2 = inside.position + Vector2(rng.randf(), rng.randf()) * inside.size
		for _blot: int in 3:
			var off: Vector2 = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.6, 0.6))
			canvas.draw_circle(at + off * reach, reach * rng.randf_range(0.4, 0.75), paper)
