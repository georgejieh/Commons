class_name OfficeStamp
extends RefCounted
## The brigade office's stamps, drawn from one source: a word in a ruled band of ink, as
## Confiscation strikes a Cadre (ADR 0023) and the office marks a household hungry or for
## reeducation (ADR 0048), boxed in a second rule when it means more, as starving. The
## rubber never prints whole: paper shows through where the ink did not take, a little at
## stage 0 and more with every stage (BowlGrime.wear()), and the ink fades a little,
## never so far that the word stops reading.

## The width of the rule cut inside a band, and of the rule boxing one, in pixels.
const RULE: float = 2.0
## Where the ink did not take, at stage 0 (x) and at the last stage (y).
const GAPS: Vector2i = Vector2i(3, 10)
## The paper showing through the ink.
const BARE: float = 0.75
## The paper between a boxed band and the rule round it, in pixels.
const BOX_GAP: float = 2.0
## How far a boxed band's rule reaches past the band, in pixels.
const BOX_REACH: float = BOX_GAP + RULE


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


## A rule of ink round a band already in place, BOX_GAP clear of it, turned by tilt about
## center: the office's second impression, boxing a word it means more.
static func boxed(
	canvas: CanvasItem, center: Vector2, tilt: float, box: Rect2, ink: Color, which: int
) -> void:
	canvas.draw_set_transform(center, tilt)
	var frame: Rect2 = box.grow(BOX_GAP + RULE / 2.0)
	canvas.draw_rect(frame, ink, false, RULE)
	_gaps(canvas, frame.size / 2.0, which)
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
