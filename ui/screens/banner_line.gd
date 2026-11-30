class_name BannerLine
extends Control
## A line of small type lettered on the title's red banner under the game's name: paper
## letters edged in ink, as a banner is painted. The banner sags, and the line hangs with
## it (Sag): each letter stands on the cloth's line and leans as it does. It takes no
## input and only fades in.

## The size of the ink laid under every letter, as the face draws an outline: about a
## quarter of it shows at each side of a stroke, a line of ink 3 px wide all round.
const OUTLINE: int = 14

## The words it prints.
var text: String = ""
## The size it is set at.
var px: int = 0

## The line the letters' middles stand on, down this control's parent.
var _line: Vector3 = Vector3.ZERO
## Each letter across the box: where it starts, and how wide it is.
var _set: PackedVector2Array = []


func _init(words: String, size_px: int) -> void:
	text = words
	px = size_px
	accessibility_name = words
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## How wide the words are at a size.
func width_at(size_px: int) -> float:
	return _wide(_font(), text, size_px)


## How tall the line's ink is: its capitals and the ink laid under them.
func ink_height() -> float:
	return ScreenKit.CAPITALS * px + OUTLINE / 2.0


## Hangs the words on a line of their parent's (Sag), their middle at middle across.
func hang(line: Vector3, middle: float) -> void:
	var font: Font = _font()
	var wide: float = width_at(px)
	var box: Rect2 = Sag.box(line, middle - wide / 2.0, middle + wide / 2.0, font.get_height(px))
	_line = line
	_set.resize(text.length())
	for letter: int in text.length():
		var upto: float = _wide(font, text.left(letter + 1), px)
		var own: float = _wide(font, text[letter], px)
		_set[letter] = Vector2(upto - own, own)
	position = box.position
	size = box.size
	queue_redraw()


## How far down the box a letter's middle stands at x across it, and how far it leans there,
## in radians.
func on_line(x: float) -> Vector2:
	var across: float = position.x + x
	return Vector2(Sag.y(_line, across) - position.y, Sag.lean(_line, across))


func _font() -> Font:
	return get_theme_font("font", CommonsTheme.TITLE)


static func _wide(font: Font, words: String, size_px: int) -> float:
	return font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size_px).x


func _draw() -> void:
	var font: Font = _font()
	# The capitals' middle stands on the line: the baseline is half their height under it.
	var foot: float = ScreenKit.CAPITALS * px / 2.0
	for pass_index: int in 2:
		for letter: int in _set.size():
			var glyph: String = text[letter]
			var wide: float = _set[letter].y
			var across: float = _set[letter].x + wide / 2.0
			var stands: Vector2 = on_line(across)
			draw_set_transform(Vector2(across, stands.x), stands.y, Vector2.ONE)
			var at: Vector2 = Vector2(-wide / 2.0, foot)
			if pass_index == 0:
				draw_char_outline(font, at, glyph, px, OUTLINE, ScreenKit.INK)
			else:
				draw_char(font, at, glyph, px, ScreenKit.PAPER)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
