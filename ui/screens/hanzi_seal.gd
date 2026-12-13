class_name HanziSeal
extends Control
## Decorative square red seal with Chinese characters written top to bottom, tilted and worn
## by corruption stage. It needs a font that has every character; without one `can_draw()`
## is false and the screen should leave the seal out.

## Ink opacity at corruption stage 0; later stages thin it.
const INK_ALPHA: float = 0.88
## Tilt of the seal, in radians.
const TILT: float = 0.05
## Border width as a share of the seal's side.
const BORDER: float = 0.06
## Character size as a share of the seal's side.
const CHARACTER: float = 0.84

var _text: String = ""
var _font: Font = null


## Creates a seal `width` wide and tall enough for the characters of `text` stacked.
func _init(text: String = "", width: float = 0.0) -> void:
	_text = text
	_font = _face_for(text)
	custom_minimum_size = Vector2(width, width * maxi(text.length(), 1) * 0.86)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


# Font that has every character of `text` (the Chinese font or the display font), or null.
static func _face_for(text: String) -> Font:
	for face: Font in [ScreenKit.ART.hanzi_font, ScreenKit.DISPLAY_BOLD]:
		if face != null and _holds(face, text):
			return face
	return null


## True when `text` is not empty and a font has every character of it.
static func can_draw(text: String) -> bool:
	return not text.is_empty() and _face_for(text) != null


static func _holds(face: Font, text: String) -> bool:
	for index: int in text.length():
		if not face.has_char(text.unicode_at(index)):
			return false
	return true


func _draw() -> void:
	if _font == null or _text.is_empty():
		return
	var wear_amount: float = BowlGrime.wear()
	var ink: Color = Color(
		BowlGrime.faded(ScreenKit.RED, wear_amount), INK_ALPHA - 0.2 * wear_amount
	)
	draw_set_transform(size / 2.0, TILT)
	var half: Vector2 = size / 2.0
	var line: float = size.x * BORDER
	draw_rect(Rect2(-half, size), ink, false, line)
	var count: int = _text.length()
	var step: float = (size.y - line * 3.0) / count
	var font_size: int = int(minf(step, size.x - line * 3.0) * CHARACTER)
	for index: int in count:
		var glyph: String = _text[index]
		var glyph_width: float = (
			_font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		)
		var top: float = -half.y + line * 1.5 + step * index
		var baseline: Vector2 = Vector2(-glyph_width / 2.0, top + step * 0.8)
		draw_string(_font, baseline, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
	draw_set_transform(Vector2.ZERO, 0.0)
