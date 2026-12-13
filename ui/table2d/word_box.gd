class_name WordBox
extends RefCounted
## Measures where a label's text is actually drawn, as a screen rectangle that can be
## narrower than the label, and helpers that control how text wraps.

## A no-break space, which does not wrap.
const NO_BREAK: String = " "

## Cache of glyph bearings by font, size and letter, since reading them copies a page of the
## font's glyph cache.
static var _bearings: Dictionary[String, Vector2] = {}


## Screen rectangle of a label's drawn text, with its lines wrapped at the label's width.
static func of(label: Label) -> Rect2:
	var rect: Rect2 = label.get_global_rect()
	if label.text.strip_edges().is_empty():
		return Rect2(rect.position, Vector2.ZERO)
	var font: Font = label.get_theme_font("font")
	var px: int = label.get_theme_font_size("font_size")
	var wrap_width: float = rect.size.x if label.autowrap_mode != TextServer.AUTOWRAP_OFF else -1.0
	var text_size: Vector2 = font.get_multiline_string_size(
		label.text, label.horizontal_alignment, wrap_width, px
	)
	var lines: int = maxi(label.get_line_count(), 1)
	text_size.y = (
		lines * font.get_height(px) + (lines - 1) * label.get_theme_constant("line_spacing")
	)
	text_size = text_size.min(rect.size)
	var offset_x: float = 0.0
	match label.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			offset_x = (rect.size.x - text_size.x) / 2.0
		HORIZONTAL_ALIGNMENT_RIGHT:
			offset_x = rect.size.x - text_size.x
	var offset_y: float = 0.0
	match label.vertical_alignment:
		VERTICAL_ALIGNMENT_CENTER:
			offset_y = (rect.size.y - text_size.y) / 2.0
		VERTICAL_ALIGNMENT_BOTTOM:
			offset_y = rect.size.y - text_size.y
	return Rect2(rect.position + Vector2(offset_x, offset_y), text_size)


## Returns `text` with its last two words joined by NO_BREAK, so a wrapped last line is
## never a single word. Text of two words or fewer, or already joined, is unchanged.
static func last_two_held(text: String) -> String:
	var last_space: int = text.rfind(" ")
	if (
		last_space <= 0
		or text.left(last_space).rfind(" ") < 0
		or text.find(NO_BREAK, last_space) >= 0
	):
		return text
	return text.left(last_space) + NO_BREAK + text.substr(last_space + 1)


## Returns `text` for the tutorial slip: the last two words joined, and each word of one or
## two letters joined to the next, so no line ends on a short word.
static func tutor_held(text: String) -> String:
	var words: PackedStringArray = text.split(" ")
	var held: String = ""
	for index: int in words.size():
		held += words[index]
		if index < words.size() - 1:
			held += NO_BREAK if is_short(words[index]) else " "
	return last_two_held(held)


## True for a word of one or two letters or digits, ignoring punctuation.
static func is_short(word: String) -> bool:
	var letters: int = 0
	for character: String in word:
		if character.to_lower() != character.to_upper() or character.is_valid_int():
			letters += 1
	return letters > 0 and letters <= 2


## Narrows a wrapped label to the smallest width that keeps its current line count, never
## narrower than its longest word. Also sets its minimum width so a container keeps it.
static func narrow(label: Label) -> void:
	var lines: int = label.get_line_count()
	var font: Font = label.get_theme_font("font")
	var px: int = label.get_theme_font_size("font_size")
	var fit_width: float = label.size.x
	var too_narrow: float = 0.0
	for word: String in label.text.replace("\n", " ").split(" ", false):
		var word_width: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		too_narrow = maxf(too_narrow, ceilf(word_width) - 1.0)
	while fit_width - too_narrow > 1.0:
		var candidate: float = floorf((fit_width + too_narrow) / 2.0)
		# A fractional width can halve onto too_narrow itself and never end.
		if candidate <= too_narrow:
			break
		_set_width(label, candidate)
		if label.get_line_count() > lines:
			too_narrow = candidate
		else:
			fit_width = candidate
	_set_width(label, fit_width)
	# The height follows the width, which a container's cached minimum size does not see.
	label.update_minimum_size()


static func _set_width(label: Label, width: float) -> void:
	label.custom_minimum_size.x = width
	label.size.x = width


## Distance from a line's top to the top of its capitals in `font` at `px`: the ascent less
## the height of a drawn capital H.
static func cap_drop(font: Font, px: int) -> float:
	var server: TextServer = TextServerManager.get_primary_interface()
	# Shaping the letter puts its glyph in the font's cache, so its bounds can be read.
	font.get_string_size("H", HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	var cap_height: float = 0.0
	for rid: RID in font.get_rids():
		var glyph: int = server.font_get_glyph_index(rid, px, "H".unicode_at(0), 0)
		if glyph == 0:
			continue
		var glyph_size: Vector2i = Vector2i(px, 0)
		cap_height = -server.font_get_glyph_offset(rid, glyph_size, glyph).y
		break
	var ascent: float = font.get_ascent(px)
	return ascent - cap_height if cap_height > 0.0 and cap_height <= ascent else ascent * 0.3


## Ink bearings of `letter` in `font` at `px`: x is how far inside its advance the ink
## starts, y how far short of its advance it ends. Read from the glyph's pixels, so words can
## be aligned by ink; an edge column counts by how much of it is covered.
static func bearings(font: Font, px: int, letter: String) -> Vector2:
	var key: String = "%d %d %s" % [font.get_instance_id(), px, letter]
	if not _bearings.has(key):
		_bearings[key] = _read_bearings(font, px, letter)
	return _bearings[key]


static func _read_bearings(font: Font, px: int, letter: String) -> Vector2:
	# An empty letter has no ink.
	if letter.is_empty():
		return Vector2.ZERO
	var server: TextServer = TextServerManager.get_primary_interface()
	# Shaping the letter puts its glyph in the font's cache, so its pixels can be read.
	var advance: float = font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	for rid: RID in font.get_rids():
		var glyph: int = server.font_get_glyph_index(rid, px, letter.unicode_at(0), 0)
		if glyph == 0:
			continue
		var glyph_size: Vector2i = Vector2i(px, 0)
		var page: int = server.font_get_glyph_texture_idx(rid, glyph_size, glyph)
		var uv: Rect2i = Rect2i(server.font_get_glyph_uv_rect(rid, glyph_size, glyph))
		if page < 0 or not uv.has_area():
			return Vector2.ZERO
		var image: Image = server.font_get_texture_image(rid, glyph_size, page)
		var inked: Vector2 = _inked(image, uv)
		var scale: float = server.font_get_glyph_size(rid, glyph_size, glyph).x / uv.size.x
		var left: float = server.font_get_glyph_offset(rid, glyph_size, glyph).x + inked.x * scale
		return Vector2(left, advance - left - (inked.y - inked.x) * scale)
	return Vector2.ZERO


## Horizontal ink extent of `box` within `image`, from the box's left: x is the first inked
## column and y the last, each counted by the most it covers.
static func _inked(image: Image, box: Rect2i) -> Vector2:
	var cover: PackedFloat32Array = []
	cover.resize(box.size.x)
	for row: int in box.size.y:
		for column: int in box.size.x:
			var alpha: float = image.get_pixelv(box.position + Vector2i(column, row)).a
			cover[column] = maxf(cover[column], alpha)
	var first: int = 0
	while first < cover.size() - 1 and cover[first] <= 0.0:
		first += 1
	var last: int = cover.size() - 1
	while last > first and cover[last] <= 0.0:
		last -= 1
	return Vector2(first + 1.0 - cover[first], last + cover[last])


## Text rectangles of every visible label under `root`, in screen coordinates.
static func all_in(root: Node) -> Array[Rect2]:
	var boxes: Array[Rect2] = []
	for child: Node in root.find_children("*", "Label", true, false):
		var label: Label = child as Label
		if label.is_visible_in_tree() and label.modulate.a > 0.01 and not label.text.is_empty():
			boxes.append(WordBox.of(label))
	return boxes
