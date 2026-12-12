class_name TypeInk
extends RefCounted
## Where a line of type's ink is. A line's own box holds more under its letters than over
## them, so type centred by that box sits low on its ground; what is set true on a board
## or a sticker is set by its ink (ADR 0045).


## The box the ink of a shaped line fills when the line starts at the origin of its
## baseline: every glyph's own box, merged. shaped is a TextLine's RID, or one line of a
## TextParagraph's. Given the outline size a label strokes its type at, the box holds the
## outline's paint too, as the font's rasteriser strokes each glyph: the eye's measure of
## outlined type, where a share of the outline size is only a guess at it.
static func box(shaped: RID, outline: int = 0) -> Rect2:
	var server: TextServer = TextServerManager.get_primary_interface()
	var ink: Rect2 = Rect2()
	var pen: float = 0.0
	for glyph: Dictionary in server.shaped_text_get_glyphs(shaped):
		var face: RID = glyph["font_rid"]
		var at_size: Vector2i = Vector2i(int(glyph["font_size"]), outline)
		var index: int = glyph["index"]
		var offset: Vector2 = glyph["offset"]
		var extent: Vector2 = server.font_get_glyph_size(face, at_size, index)
		if extent.x > 0.0 and extent.y > 0.0:
			var from: Vector2 = server.font_get_glyph_offset(face, at_size, index)
			var glyph_box: Rect2 = Rect2(Vector2(pen, 0.0) + offset + from, extent)
			ink = glyph_box if ink.size == Vector2.ZERO else ink.merge(glyph_box)
		pen += float(glyph["advance"])
	return ink


## The box a label's ink fills in the label's own pixels, before any turn. outlined adds the
## paint the font strokes round each glyph at the label's outline size, which the eye takes
## for part of the word.
static func of_label(label: Label, outlined: bool = false) -> Rect2:
	var font: Font = label.get_theme_font("font")
	var px: int = label.get_theme_font_size("font_size")
	var outline: int = label.get_theme_constant("outline_size") if outlined else 0
	var line: TextLine = TextLine.new()
	line.add_string(label.text, font, px)
	var ink: Rect2 = box(line.get_rid(), outline)
	var offset: Vector2 = label.get_theme_stylebox("normal").get_offset()
	return Rect2(ink.position + offset + Vector2(0.0, font.get_ascent(px)), ink.size)
