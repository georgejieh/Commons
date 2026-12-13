class_name InkSeal
extends Control
## Round stamp-ink seal with two rings and a word across the middle, shown at a slant. It
## marks something as settled, such as an approved purchase. `press()` shows it with a stamp
## animation.

## Ink opacity; below 1 so what is under the seal shows through.
const INK_ALPHA: float = 0.86
## Tilt of the seal, in radians.
const TILT: float = -0.2
## Outer ring width as a share of the seal's radius.
const RING: float = 0.07
## Inner ring radius as a share of the seal's radius.
const INNER: float = 0.8
## Half the height of the word band as a share of the seal's radius.
const BAND: float = 0.36
## Maximum share of the seal's width the word may take; longer words shrink.
const WORD_FIT: float = 0.82

var _word: String = ""
var _ink: Color = ScreenKit.RED
var _font: Font = ScreenKit.DISPLAY_BOLD


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Sets the seal's `text` (shown in capitals), `ink` colour and `width`; height equals width.
func prepare(text: String, ink: Color, width: float) -> void:
	_word = text.to_upper()
	_ink = ink
	custom_minimum_size = Vector2.ONE * width
	size = Vector2.ONE * width
	pivot_offset = size / 2.0
	queue_redraw()


## Shows the seal with a stamp animation.
func press() -> void:
	visible = true
	rotation = 0.0
	UiMotion.stamp(self)


## The seal's word in capitals, for tests.
func word() -> String:
	return _word


func _draw() -> void:
	var radius: float = size.x / 2.0
	var ink: Color = Color(_ink, INK_ALPHA)
	draw_set_transform(size / 2.0, TILT)
	var width: float = radius * RING
	draw_arc(Vector2.ZERO, radius - width, 0.0, TAU, 64, ink, width, true)
	draw_arc(Vector2.ZERO, radius * INNER, 0.0, TAU, 64, ink, width * 0.4, true)
	var band_half: float = radius * BAND
	var band: Rect2 = Rect2(-radius, -band_half, radius * 2.0, band_half * 2.0)
	draw_rect(band, Color(ScreenKit.STYLE.paper_bright, 0.9))
	draw_rect(band, ink, false, width * 0.6)
	var font_size: int = int(band_half * 1.35)
	var text_width: float = _font.get_string_size(_word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var max_width: float = radius * 2.0 * WORD_FIT
	if text_width > max_width:
		font_size = int(font_size * max_width / text_width)
		text_width = max_width
	var baseline: Vector2 = Vector2(-text_width / 2.0, font_size * 0.36)
	draw_string(_font, baseline, _word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
	draw_set_transform(Vector2.ZERO, 0.0)
