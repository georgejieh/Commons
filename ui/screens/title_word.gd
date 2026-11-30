class_name TitleWord
extends Control
## The game's name on the title, lettered on the poster's red banner the way the poster
## was printed: ink for the key line, a vermilion pass and the gold over it. The banner
## sags, and the word hangs with it (Sag): each letter stands on the cloth's line and leans
## as it does. It is the title's one moment (art/STYLE.md, Motion): each letter is pressed
## down from large to its place, one after another, and stays. Nothing is clean: at stage 0
## the type sits a hair uneven and the vermilion pass is a little out of register, and each
## corruption stage sets both further off. Under reduced motion the word stands printed at
## once.

## The width, in pixels, of the ink laid under every letter.
const OUTLINE: int = 20
## The face keeps room over its capitals that this word has no use for. This share of the
## size is left off the top of its box, so the line above sits as close as lines do.
const HEAD: float = 0.26
## The share of the size left off the foot of the box, for the room under the line.
const FOOT: float = 0.2
## How far, in pixels, a letter sits off its line at stage 0.
const DROP: float = 1.5
## How far, in radians, a letter sits off upright at stage 0.
const LEAN: float = 0.007
## How much further each stage sets the type off, as a share of stage 0's unevenness.
const WORSE_PER_STAGE: float = 0.35
## How far, in pixels, the vermilion pass lies out of register at rest at stage 0.
const SLIP: float = 3.0
## How much further each stage sets the vermilion pass out of register, in pixels.
const SLIP_PER_STAGE: float = 0.5
## How far, in pixels, the vermilion pass lies out of register as its letter lands.
const SLIP_LANDING: float = 9.0
## The way the vermilion pass slips from the ink, to the right and a little down.
const SLIP_ALONG: Vector2 = Vector2(1.0, 0.6)
## A letter comes down turned by up to this much.
const TURN: float = 0.06
## The seed of each letter's drop, lean and landing turn, so the word prints the same every time.
const SEED: int = 5179
## The small letters with nothing over their middles; every other stands a capital's height.
const SHORT: String = "acegmnopqrsuvwxyz"

## The word it prints.
var text: String = ""
## The size it is set at: display type, which holds its size (ADR 0034).
var px: int = 0
## Seconds into the pressing. Letters land as it passes them.
var clock: float = 0.0:
	set(value):
		clock = value
		queue_redraw()

var _font: Font = ScreenKit.DISPLAY_BOLD
## The line the letters' middles stand on, down this control's parent (Sag); level through
## the box's own middle until the word is hung.
var _line: Vector3 = Vector3.ZERO
var _hung: bool = false
## Each letter's seeded drop, lean and landing turn, as shares of DROP, LEAN and TURN.
var _set: Array[Vector3] = []


func _init(word: String, size_px: int) -> void:
	text = word
	px = size_px
	accessibility_name = word
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = SEED
	for _letter: int in text.length():
		var drop: float = random.randf_range(-1.0, 1.0)
		var lean: float = random.randf_range(-1.0, 1.0)
		_set.append(Vector3(drop, lean, random.randf_range(-1.0, 1.0)))
	clock = seconds()


func _get_minimum_size() -> Vector2:
	var wide: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	return Vector2(wide, _font.get_height(px) - (HEAD + FOOT) * px)


## How tall the word's ink is: its capitals and the ink laid under them.
func ink_height() -> float:
	return ScreenKit.CAPITALS * px + OUTLINE


## Where a letter's middle is across the word, from its left end.
func letter_middle(letter: int) -> float:
	var upto: float = (
		_font.get_string_size(text.left(letter + 1), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	)
	var wide: float = _font.get_string_size(text[letter], HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	return upto - wide / 2.0


## How far over its middle a letter's ink reaches: to the head of a capital or of a small
## letter, with the ink laid under it. Its feet are half ink_height() under its middle.
func reach_over(letter: int) -> float:
	var head: float = ScreenKit.SMALLS if SHORT.contains(text[letter]) else ScreenKit.CAPITALS
	return (head - ScreenKit.CAPITALS / 2.0) * px + OUTLINE / 2.0


## Hangs the word on a line of its parent's (Sag), its middle at middle across: its box
## holds every letter where the line puts it.
func hang(line: Vector3, middle: float) -> void:
	var least: Vector2 = get_minimum_size()
	var box: Rect2 = Sag.box(line, middle - least.x / 2.0, middle + least.x / 2.0, least.y)
	_line = line
	_hung = true
	position = box.position
	size = box.size
	queue_redraw()


## How long the whole word takes to press.
func seconds() -> float:
	var presets: MotionPresets = UiMotion.PRESETS
	return presets.letter_stagger * maxi(text.length() - 1, 0) + presets.letter_time


## Presses the word after delay seconds. Returns how long after the delay its last
## letter starts down, which is when the next piece of the page may follow; 0 under
## reduced motion, where the word is printed already.
func press(delay: float) -> float:
	if UiMotion.reduced():
		return 0.0
	clock = 0.0
	var tween: Tween = create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(Audio.fill.bind(AudioEvents.MOTION_STAMP))
	tween.tween_property(self, "clock", seconds(), seconds())
	return seconds() - UiMotion.PRESETS.letter_time


## Whether every letter is down.
func is_printed() -> bool:
	return clock >= seconds()


## How far a letter has come down, 0 to 1.
func landed(letter: int) -> float:
	var presets: MotionPresets = UiMotion.PRESETS
	return clampf((clock - letter * presets.letter_stagger) / presets.letter_time, 0.0, 1.0)


## How far the vermilion pass lies out of register at rest at a corruption stage.
static func slip(stage: int) -> float:
	return SLIP + SLIP_PER_STAGE * stage


## How uneven the type sits at a corruption stage, as a multiple of stage 0.
static func unevenness(stage: int) -> float:
	return 1.0 + WORSE_PER_STAGE * stage


## How far down the box a letter's middle stands at x across it, and how far it leans there,
## in radians.
func on_line(x: float) -> Vector2:
	if not _hung:
		return Vector2(size.y / 2.0, 0.0)
	return Vector2(Sag.y(_line, position.x + x) - position.y, Sag.lean(_line, position.x + x))


func _draw() -> void:
	var stage: int = ArtStages.art_stage()
	var tall: float = get_minimum_size().y
	# The ink under every letter first, then the vermilion, then the gold, as a label
	# lays its outline under all of its type.
	for layer: int in 3:
		for letter: int in text.length():
			if landed(letter) > 0.0:
				_draw_letter(layer, letter, stage, tall)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Draws one pass of one letter of a word whose line is tall pixels deep.
func _draw_letter(layer: int, letter: int, stage: int, tall: float) -> void:
	var presets: MotionPresets = UiMotion.PRESETS
	var down: float = landed(letter)
	var pressed: float = Tween.interpolate_value(
		0.0, 1.0, down, 1.0, Tween.TRANS_BACK, Tween.EASE_OUT
	)
	var glyph: String = text[letter]
	var upto: String = text.substr(0, letter + 1)
	var wide: float = _font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	var left: float = _font.get_string_size(upto, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x - wide
	var uneven: float = unevenness(stage)
	var rest: Vector3 = _set[letter]
	var stands: Vector2 = on_line(left + wide / 2.0)
	var middle: Vector2 = Vector2(left + wide / 2.0, stands.x + rest.x * DROP * uneven)
	var turn: float = stands.y
	turn += lerpf(rest.z * TURN, rest.y * LEAN * uneven, minf(pressed, 1.0))
	var grown: float = lerpf(presets.letter_from_scale, 1.0, pressed)
	draw_set_transform(middle, turn, Vector2.ONE * grown)
	var at: Vector2 = Vector2(-wide / 2.0, _font.get_ascent(px) - HEAD * px - tall / 2.0)
	var ink: float = minf(down * 2.5, 1.0)
	match layer:
		0:
			draw_char_outline(_font, at, glyph, px, OUTLINE, Color(ScreenKit.INK, ink))
		1:
			var off: float = lerpf(SLIP_LANDING, slip(stage), ease(down, 0.3))
			draw_char(_font, at + SLIP_ALONG * off, glyph, px, Color(ScreenKit.RED, ink))
		2:
			draw_char(_font, at, glyph, px, Color(ScreenKit.GOLD, ink))
