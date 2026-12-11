class_name WordBox
extends RefCounted
## Where a label's words are inked, as a box on screen, narrower than the label where its
## lines are shorter: what a thing lying over a paper must keep clear of (ADR 0046).

## The space that does not break a line.
const NO_BREAK: String = " "

## Each glyph's bearings once read, by font, size and letter: reading them copies a page
## of the font's cache.
static var _bearings: Dictionary[String, Vector2] = {}


## The box a label's words take on screen, its lines as wrapped at its width.
static func of(label: Label) -> Rect2:
	var rect: Rect2 = label.get_global_rect()
	if label.text.strip_edges().is_empty():
		return Rect2(rect.position, Vector2.ZERO)
	var font: Font = label.get_theme_font("font")
	var px: int = label.get_theme_font_size("font_size")
	var across_at: float = rect.size.x if label.autowrap_mode != TextServer.AUTOWRAP_OFF else -1.0
	var block: Vector2 = font.get_multiline_string_size(
		label.text, label.horizontal_alignment, across_at, px
	)
	var lines: int = maxi(label.get_line_count(), 1)
	block.y = lines * font.get_height(px) + (lines - 1) * label.get_theme_constant("line_spacing")
	block = block.min(rect.size)
	var across: float = 0.0
	match label.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			across = (rect.size.x - block.x) / 2.0
		HORIZONTAL_ALIGNMENT_RIGHT:
			across = rect.size.x - block.x
	var down: float = 0.0
	match label.vertical_alignment:
		VERTICAL_ALIGNMENT_CENTER:
			down = (rect.size.y - block.y) / 2.0
		VERTICAL_ALIGNMENT_BOTTOM:
			down = rect.size.y - block.y
	return Rect2(rect.position + Vector2(across, down), block)


## text with its last two words held together by NO_BREAK, so where it wraps its last line
## is never one word; a text of two words or fewer, or held already, is left alone.
static func last_two_held(text: String) -> String:
	var last: int = text.rfind(" ")
	if last <= 0 or text.left(last).rfind(" ") < 0 or text.find(NO_BREAK, last) >= 0:
		return text
	return text.left(last) + NO_BREAK + text.substr(last + 1)


## text as the tutor's slip sets it: its last two words held together, and each word of
## one or two letters held to the word after it, so no line of it ends on one where the
## words would fit another way (fix 14: a line ended on "so", on "I" and on "me").
static func tutor_held(text: String) -> String:
	var words: PackedStringArray = text.split(" ")
	var held: String = ""
	for index: int in words.size():
		held += words[index]
		if index < words.size() - 1:
			held += NO_BREAK if is_short(words[index]) else " "
	return last_two_held(held)


## True for a word of one or two letters or figures, its punctuation aside.
static func is_short(word: String) -> bool:
	var letters: int = 0
	for character: String in word:
		if character.to_lower() != character.to_upper() or character.is_valid_int():
			letters += 1
	return letters > 0 and letters <= 2


## Narrows a wrapped label to the least width at which it breaks into no more lines than
## it does now: a paper round it is then as wide as its words, its lines as even as they
## go. Never narrower than its longest word. Sets its least width too, so a container
## keeps it.
static func narrow(label: Label) -> void:
	var lines: int = label.get_line_count()
	var font: Font = label.get_theme_font("font")
	var px: int = label.get_theme_font_size("font_size")
	var fits: float = label.size.x
	var short: float = 0.0
	for word: String in label.text.replace("\n", " ").split(" ", false):
		var across: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		short = maxf(short, ceilf(across) - 1.0)
	while fits - short > 1.0:
		var tried: float = floorf((fits + short) / 2.0)
		# A width that is no whole pixel can halve onto short itself, and never end.
		if tried <= short:
			break
		_set_width(label, tried)
		if label.get_line_count() > lines:
			short = tried
		else:
			fits = tried
	_set_width(label, fits)
	# Its height follows its width, which a container's cached least size does not see.
	label.update_minimum_size()


static func _set_width(label: Label, width: float) -> void:
	label.custom_minimum_size.x = width
	label.size.x = width


## How far below a line's top its capitals' tops stand in font at px: the ascent less
## the height of a capital H as the font draws it.
static func cap_drop(font: Font, px: int) -> float:
	var server: TextServer = TextServerManager.get_primary_interface()
	# Shaping the letter puts its glyph in the font's cache, so its bounds can be read.
	font.get_string_size("H", HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	var cap: float = 0.0
	for rid: RID in font.get_rids():
		var glyph: int = server.font_get_glyph_index(rid, px, "H".unicode_at(0), 0)
		if glyph == 0:
			continue
		var at: Vector2i = Vector2i(px, 0)
		cap = -server.font_get_glyph_offset(rid, at, glyph).y
		break
	var ascent: float = font.get_ascent(px)
	return ascent - cap if cap > 0.0 and cap <= ascent else ascent * 0.3


## How far inside its advance the ink of the character letter starts (x), and how far short
## of its advance it ends (y), in font at px, read from the glyph's own pixels: what lines
## words up by their ink, not their advance. An edge column counts by how much it covers.
static func bearings(font: Font, px: int, letter: String) -> Vector2:
	var key: String = "%d %d %s" % [font.get_instance_id(), px, letter]
	if not _bearings.has(key):
		_bearings[key] = _read_bearings(font, px, letter)
	return _bearings[key]


static func _read_bearings(font: Font, px: int, letter: String) -> Vector2:
	# No letter has no ink to read.
	if letter.is_empty():
		return Vector2.ZERO
	var server: TextServer = TextServerManager.get_primary_interface()
	# Shaping the letter puts its glyph in the font's cache, so its pixels can be read.
	var advance: float = font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	for rid: RID in font.get_rids():
		var glyph: int = server.font_get_glyph_index(rid, px, letter.unicode_at(0), 0)
		if glyph == 0:
			continue
		var at: Vector2i = Vector2i(px, 0)
		var page: int = server.font_get_glyph_texture_idx(rid, at, glyph)
		var uv: Rect2i = Rect2i(server.font_get_glyph_uv_rect(rid, at, glyph))
		if page < 0 or not uv.has_area():
			return Vector2.ZERO
		var image: Image = server.font_get_texture_image(rid, at, page)
		var inked: Vector2 = _inked(image, uv)
		var scale: float = server.font_get_glyph_size(rid, at, glyph).x / uv.size.x
		var left: float = server.font_get_glyph_offset(rid, at, glyph).x + inked.x * scale
		return Vector2(left, advance - left - (inked.y - inked.x) * scale)
	return Vector2.ZERO


## Where the ink in box of image starts (x) and ends (y) across, from box's left: its first
## and last inked columns, each counted by the most it covers.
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


## The words of every label shown inside root, as boxes on screen.
static func all_in(root: Node) -> Array[Rect2]:
	var made: Array[Rect2] = []
	for found: Node in root.find_children("*", "Label", true, false):
		var label: Label = found as Label
		if label.is_visible_in_tree() and label.modulate.a > 0.01 and not label.text.is_empty():
			made.append(WordBox.of(label))
	return made
