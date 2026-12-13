class_name TitleWord
extends Control
## The game's name on the title: lettering art laid over the poster's banner at the current
## corruption stage, so it ages with the painting. Its size does not scale with text size;
## `accessibility_name` gives the word to screen readers. Each letter is pressed down from
## large into place in turn; with reduced motion the whole word appears at once.

## Maximum rotation in radians of a letter as it lands.
const TURN: float = 0.06
## Random seed for the letters' landing turns, so the animation is identical every time.
const SEED: int = 5179

## The word shown.
var text: String = ""
## Seconds into the animation; each letter lands as the clock passes its start time.
var clock: float = 0.0:
	set(value):
		clock = value
		queue_redraw()

var _art: Texture2D = null
## Where each letter's box begins across the picture, plus where the last ends, as
## fractions of the picture's width.
var _letters: PackedFloat32Array = []
## Each letter's landing turn as a fraction of TURN (-1 to 1).
var _turns: PackedFloat32Array = []


## `art` is a picture of `word`; `letters` holds where each letter's box begins and where
## the last ends, as fractions of the picture's width (one more entry than letters).
func _init(word: String, art: Texture2D, letters: PackedFloat32Array) -> void:
	text = word
	_art = art
	_letters = letters
	accessibility_name = word
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED
	for _letter: int in letter_count():
		_turns.append(rng.randf_range(-1.0, 1.0))
	clock = seconds()


## Positions the picture over `box` of its parent (the banner's cloth in the painting).
func hang(box: Rect2) -> void:
	position = box.position
	size = box.size
	queue_redraw()


## The lettering picture, for tests.
func picture() -> Texture2D:
	return _art


## Number of letters (one box each).
func letter_count() -> int:
	return _letters.size() - 1


## Box of letter `letter` in this control's pixels.
func letter_box(letter: int) -> Rect2:
	var box_left: float = _letters[letter] * size.x
	return Rect2(box_left, 0.0, _letters[letter + 1] * size.x - box_left, size.y)


## Seconds the whole word takes to press.
func seconds() -> float:
	var presets: MotionPresets = UiMotion.PRESETS
	return presets.letter_stagger * maxi(letter_count() - 1, 0) + presets.letter_time


## Starts the animation after `delay` seconds. Returns the time after the delay at which
## the last letter starts down (when the next page piece may follow); 0 with reduced motion.
func press(delay: float) -> float:
	if UiMotion.reduced():
		return 0.0
	clock = 0.0
	var tween: Tween = create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(Audio.fill.bind(AudioEvents.MOTION_STAMP))
	tween.tween_property(self, "clock", seconds(), seconds())
	return seconds() - UiMotion.PRESETS.letter_time


## True when every letter has landed.
func is_printed() -> bool:
	return clock >= seconds()


## Landing progress of `letter`, from 0 to 1.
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
		var progress: float = landed(letter)
		if progress <= 0.0:
			continue
		var pressed: float = Tween.interpolate_value(
			0.0, 1.0, progress, 1.0, Tween.TRANS_BACK, Tween.EASE_OUT
		)
		var box: Rect2 = letter_box(letter)
		var region: Rect2 = Rect2(
			_letters[letter] * extent.x, 0.0, box.size.x / size.x * extent.x, extent.y
		)
		var letter_scale: float = lerpf(presets.letter_from_scale, 1.0, pressed)
		var angle: float = _turns[letter] * TURN * (1.0 - minf(pressed, 1.0))
		draw_set_transform(box.get_center(), angle, Vector2.ONE * letter_scale)
		var tint: Color = Color(1.0, 1.0, 1.0, minf(progress * 2.5, 1.0))
		draw_texture_rect_region(_art, Rect2(-box.size / 2.0, box.size), region, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
