class_name OfficeStamp
extends RefCounted
## The brigade office's stamps, drawn from one source: a word in a ruled band of ink, as
## Confiscation strikes a Cadre (ADR 0023) and the office marks a household for reeducation
## (ADR 0048), and a round stamp with a picture in it, as it marks a household hungry. The
## rubber never prints whole: paper shows through where the ink did not take, a little at
## stage 0 and more with every stage (BowlGrime.wear()), and the ink fades a little,
## never so far that the word stops reading.

## The width of the rule cut inside a band or round a stamp, in pixels.
const RULE: float = 2.0
## Where the ink did not take, at stage 0 (x) and at the last stage (y).
const GAPS: Vector2i = Vector2i(3, 10)
## The paper showing through the ink.
const BARE: float = 0.75


## Stamps word in type_size type in a band of ink about center, turned by tilt, its word
## in the paper's colour, pad clear of the band's edges. which seeds where the ink missed.
## Returns the band about its own middle.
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
	var font: Font = ScreenKit.DISPLAY_BOLD
	var wide: Vector2 = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, type_size)
	canvas.draw_set_transform(center, tilt)
	var box: Rect2 = Rect2(-wide / 2.0, wide).grow_individual(pad.x, pad.y, pad.x, pad.y)
	canvas.draw_rect(box, ink)
	canvas.draw_rect(box.grow(-RULE * 1.5), Color(ScreenKit.PAPER, 0.85), false, RULE)
	var baseline: Vector2 = Vector2(-wide.x / 2.0, font.get_ascent(type_size) - wide.y / 2.0)
	canvas.draw_string(
		font, baseline, word, HORIZONTAL_ALIGNMENT_LEFT, -1, type_size, ScreenKit.PAPER
	)
	_gaps(canvas, box.size / 2.0, which)
	canvas.draw_set_transform(Vector2.ZERO, 0.0)
	return box


## Size of a band stamp's box for word at type_size with pad, before it is turned.
static func band_size(word: String, type_size: int, pad: Vector2) -> Vector2:
	var font: Font = ScreenKit.DISPLAY_BOLD
	return font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, type_size) + pad * 2.0


## A round stamp's ring of ink about center, radius out, turned by tilt, with its rule
## cut inside it; whatever is drawn in it after is drawn turned with it, until
## end() is called. which seeds where the ink missed.
static func ring(
	canvas: CanvasItem, center: Vector2, radius: float, tilt: float, ink: Color, which: int
) -> void:
	canvas.draw_set_transform(center, tilt)
	canvas.draw_arc(Vector2.ZERO, radius - RULE, 0.0, TAU, 40, ink, RULE * 2.0, true)
	canvas.draw_arc(Vector2.ZERO, radius - RULE * 4.0, 0.0, TAU, 36, ink, RULE * 0.6, true)
	_gaps(canvas, Vector2.ONE * radius * 0.7, which)


## A second impression struck across a stamp already in place: two bars of ink through its
## middle, turned by tilt about center, half long each side.
static func strike(
	canvas: CanvasItem, center: Vector2, half: float, tilt: float, ink: Color, which: int
) -> void:
	canvas.draw_set_transform(center, tilt)
	for row: float in [-RULE * 2.5, RULE * 2.5]:
		canvas.draw_line(Vector2(-half, row), Vector2(half, row), ink, RULE * 2.0, true)
	_gaps(canvas, Vector2(half, RULE * 3.0), which)
	canvas.draw_set_transform(Vector2.ZERO, 0.0)


## Puts the canvas back square after a stamp drawn turned.
static func end(canvas: CanvasItem) -> void:
	canvas.draw_set_transform(Vector2.ZERO, 0.0)


## The office's ink as handled: faded a little with the stage.
static func inked(clean: Color) -> Color:
	return BowlGrime.faded(clean, BowlGrime.wear())


## Paper showing through the ink inside half either side of the middle, where the rubber
## did not take.
static func _gaps(canvas: CanvasItem, half: Vector2, which: int) -> void:
	var worn: float = BowlGrime.wear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = which
	var paper: Color = Color(BowlGrime.aged(ScreenKit.PAPER, worn), BARE)
	for _gap: int in roundi(lerpf(GAPS.x, GAPS.y, worn)):
		var at: Vector2 = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * half
		canvas.draw_circle(at, rng.randf_range(0.6, 1.2 + worn * 0.8), paper)
