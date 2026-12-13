class_name ScarceStamp
extends Control
## Stamp on the top right of a rare Cadre's picture (ModifierDef.Rarity.RARE): a word in a
## ruled box of stamp ink at a slant. It is patchy and slightly doubled, and corruption thins
## the ink further. `press()` plays a stamp animation after the counter's cards arrive.

## Size of the ruled box before tilting, in pixels.
const BOX: Vector2 = Vector2(150, 48)
## Padding around the box so its tilted corners stay inside the control, in pixels.
const ROOM: Vector2 = Vector2(8, 14)
## Tilt of the box, in radians.
const TILT: float = 0.1
## Distance of the stamp's ink from the picture's top and right edges, in pixels.
const CLEAR: float = 6.0
## Maximum offset of the second, slipped impression, in pixels.
const SLIP: Vector2 = Vector2(4.0, 1.5)
## Width of the box's outer rule, in pixels.
const BORDER: float = 3.0
## Font size of the word; fixed because it is part of the stamp art.
const WORD_SIZE: int = 27
## Maximum share of the box's width the word may fill; longer words shrink.
const WORD_FIT: float = 0.84
## Opacity of the paper behind the ink, so the word is readable over the picture.
const GROUND: float = 0.84
## Random seed for the patchy ink, so it looks the same every time.
const SEED: int = 6143
## Number of specks where the ground shows through the ink: x with no wear, y at full wear.
const THIN: Vector2i = Vector2i(14, 70)
## Number of breaks in the border: x with no wear, y at full wear.
const BREAKS: Vector2i = Vector2i(1, 5)

var _word: String = ""
var _ink: Color = ScreenKit.RED
var _font: Font = ScreenKit.DISPLAY_BOLD
var _pressing: Tween = null


func _init(text: String = "", ink: Color = ScreenKit.RED) -> void:
	_word = text.to_upper()
	_ink = ink
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = BOX + ROOM * 2.0
	size = custom_minimum_size


## Positions the stamp at the top right corner of a picture `picture_width` pixels wide.
func place_on(picture_width: float) -> void:
	var ink: Rect2 = ink_rect()
	position = Vector2(picture_width - CLEAR - ink.end.x, CLEAR - ink.position.y)


## Bounding rect of the stamp's ink, including tilt and slip, in the control's own pixels.
func ink_rect() -> Rect2:
	var half: Vector2 = Vector2(
		BOX.x / 2.0 * cos(TILT) + BOX.y / 2.0 * sin(TILT),
		BOX.x / 2.0 * sin(TILT) + BOX.y / 2.0 * cos(TILT)
	)
	return Rect2(size / 2.0 - half, half * 2.0 + SLIP)


## The stamp's word in capitals, for tests.
func word() -> String:
	return _word


## Presses every stamp under `root` after `after` seconds, so the cards arrive first.
static func press_under(root: Node, after: float) -> void:
	for found: Node in root.find_children("*", "Control", true, false):
		var stamp: ScarceStamp = found as ScarceStamp
		if stamp != null:
			stamp.press(after)


## Plays the stamp animation after `after` seconds; does nothing with reduced motion.
func press(after: float) -> void:
	if UiMotion.reduced() or not is_inside_tree():
		return
	if _pressing != null and _pressing.is_valid():
		_pressing.kill()
	modulate.a = 0.0
	_pressing = create_tween()
	_pressing.tween_interval(after)
	_pressing.tween_callback(land)


## Plays the stamp animation now and returns its tween, or null with reduced motion.
func land() -> Tween:
	return UiMotion.stamp(self)


func _draw() -> void:
	var wear_amount: float = BowlGrime.wear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED
	var ink: Color = BowlGrime.faded(_ink, wear_amount)
	ink.a = 0.94 - 0.2 * wear_amount
	var paper: Color = BowlGrime.aged(ScreenKit.STYLE.paper_bright, wear_amount * 0.5)
	var box: Rect2 = Rect2(-BOX / 2.0, BOX)
	draw_set_transform(size / 2.0, TILT)
	draw_rect(box, Color(paper, GROUND))
	# A faint second impression beside the first, as if the stamp slipped.
	_impression(box, Color(ink, ink.a * 0.2), Vector2(2.0 + 2.0 * wear_amount, 1.5))
	_impression(box, ink, Vector2.ZERO)
	_thin_ink(box, paper, wear_amount, rng)
	draw_set_transform(Vector2.ZERO, 0.0)


func _impression(box: Rect2, ink: Color, offset: Vector2) -> void:
	var moved: Rect2 = Rect2(box.position + offset, box.size)
	draw_rect(moved.grow(-BORDER / 2.0), ink, false, BORDER)
	draw_rect(moved.grow(-BORDER * 2.2), ink, false, 1.0)
	var font_size: int = WORD_SIZE
	var word_width: float = _font.get_string_size(_word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var max_width: float = BOX.x * WORD_FIT
	if word_width > max_width:
		font_size = int(font_size * max_width / word_width)
		word_width = max_width
	var baseline: Vector2 = offset + Vector2(-word_width / 2.0, font_size * 0.36)
	draw_string(_font, baseline, _word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)


# Lets the ground show through as specks in the ink and breaks in the border, more with wear.
func _thin_ink(box: Rect2, paper: Color, wear_amount: float, rng: RandomNumberGenerator) -> void:
	for _speck: int in roundi(lerpf(THIN.x, THIN.y, wear_amount)):
		var at: Vector2 = Vector2(
			rng.randf_range(box.position.x, box.end.x), rng.randf_range(box.position.y, box.end.y)
		)
		draw_circle(at, rng.randf_range(0.4, 0.9 + 0.5 * wear_amount), paper)
	for _break: int in roundi(lerpf(BREAKS.x, BREAKS.y, wear_amount)):
		var along: float = rng.randf_range(box.position.x, box.end.x)
		var edge: float = box.position.y if rng.randf() < 0.5 else box.end.y
		draw_circle(Vector2(along, edge), BORDER * rng.randf_range(0.7, 1.1), paper)
