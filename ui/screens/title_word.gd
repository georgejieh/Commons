class_name TitleWord
extends Control
## The game's name on the title (ADR 0045): brushed in gold on the poster's red banner by
## the painting's own hand, kept as paint alone and laid over the banner at the stage the
## art shows, so it fades, cracks and runs as the painting does. It is lettered art, which
## holds its size; the word itself names it for a screen reader. It is the title's one
## moment (art/STYLE.md, Motion): each letter is pressed down from large to its place, one
## after another, through the box of the picture that holds it, and stays. Under reduced
## motion the word stands whole at once.

## A letter comes down turned by up to this much, in radians.
const TURN: float = 0.06
## The seed of each letter's landing turn, so the word is pressed the same every time.
const SEED: int = 5179

## The word it shows.
var text: String = ""
## Seconds into the pressing. Letters land as it passes them.
var clock: float = 0.0:
	set(value):
		clock = value
		queue_redraw()

var _art: Texture2D = null
## Where each letter's box begins across the picture, and where the last ends, as shares
## of its width.
var _letters: PackedFloat32Array = []
## Each letter's seeded landing turn, as a share of TURN.
var _turns: PackedFloat32Array = []


## The word a picture of lettering shows, and where its letters' boxes begin and end
## across the picture, as shares of its width: one more than it has letters.
func _init(word: String, art: Texture2D, letters: PackedFloat32Array) -> void:
	text = word
	_art = art
	_letters = letters
	accessibility_name = word
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = SEED
	for _letter: int in letter_count():
		_turns.append(random.randf_range(-1.0, 1.0))
	clock = seconds()


## Lays the picture over a box of its parent: where the painting has the banner's cloth.
func hang(box: Rect2) -> void:
	position = box.position
	size = box.size
	queue_redraw()


## The picture of the lettering, for tests.
func picture() -> Texture2D:
	return _art


## How many boxes the word is pressed through: one a letter.
func letter_count() -> int:
	return _letters.size() - 1


## A letter's box, in this control's own pixels.
func letter_box(letter: int) -> Rect2:
	var left: float = _letters[letter] * size.x
	return Rect2(left, 0.0, _letters[letter + 1] * size.x - left, size.y)


## How long the whole word takes to press.
func seconds() -> float:
	var presets: MotionPresets = UiMotion.PRESETS
	return presets.letter_stagger * maxi(letter_count() - 1, 0) + presets.letter_time


## Presses the word after delay seconds. Returns how long after the delay its last
## letter starts down, which is when the next piece of the page may follow; 0 under
## reduced motion, where the word stands already.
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


func _draw() -> void:
	if is_printed():
		draw_texture_rect(_art, Rect2(Vector2.ZERO, size), false)
		return
	var presets: MotionPresets = UiMotion.PRESETS
	var extent: Vector2 = _art.get_size()
	for letter: int in letter_count():
		var down: float = landed(letter)
		if down <= 0.0:
			continue
		var pressed: float = Tween.interpolate_value(
			0.0, 1.0, down, 1.0, Tween.TRANS_BACK, Tween.EASE_OUT
		)
		var box: Rect2 = letter_box(letter)
		var region: Rect2 = Rect2(
			_letters[letter] * extent.x, 0.0, box.size.x / size.x * extent.x, extent.y
		)
		var grown: float = lerpf(presets.letter_from_scale, 1.0, pressed)
		var turn: float = _turns[letter] * TURN * (1.0 - minf(pressed, 1.0))
		draw_set_transform(box.get_center(), turn, Vector2.ONE * grown)
		var paint: Color = Color(1.0, 1.0, 1.0, minf(down * 2.5, 1.0))
		draw_texture_rect_region(_art, Rect2(-box.size / 2.0, box.size), region, paint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
