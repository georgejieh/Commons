class_name WordBox
extends RefCounted
## Where a label's words are inked, as a box on screen, narrower than the label where its
## lines are shorter: what a thing lying over a paper must keep clear of (ADR 0046).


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


## The words of every label shown inside root, as boxes on screen.
static func all_in(root: Node) -> Array[Rect2]:
	var made: Array[Rect2] = []
	for found: Node in root.find_children("*", "Label", true, false):
		var label: Label = found as Label
		if label.is_visible_in_tree() and label.modulate.a > 0.01 and not label.text.is_empty():
			made.append(WordBox.of(label))
	return made
