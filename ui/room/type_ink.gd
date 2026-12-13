class_name TypeInk
extends RefCounted
## Measures the box a line of type's ink fills. A line's own box has more space below the
## letters than above, so centring by it sits text low; ink boxes centre it truly.


## Returns the box the ink of the shaped line `shaped` fills when the line starts at the
## origin of its baseline: every glyph's box, merged. `shaped` is a TextLine's RID, or a line
## of a TextParagraph's. With `outline` (the label's outline size), the box includes the
## outline's paint as the font rasteriser strokes each glyph.
static func box(shaped: RID, outline: int = 0) -> Rect2:
	var server: TextServer = TextServerManager.get_primary_interface()
	var ink: Rect2 = Rect2()
	var pen: float = 0.0
	for glyph: Dictionary in server.shaped_text_get_glyphs(shaped):
		var font_rid: RID = glyph["font_rid"]
		var size_key: Vector2i = Vector2i(int(glyph["font_size"]), outline)
		var index: int = glyph["index"]
		var offset: Vector2 = glyph["offset"]
		var extent: Vector2 = server.font_get_glyph_size(font_rid, size_key, index)
		if extent.x > 0.0 and extent.y > 0.0:
			var bearing: Vector2 = server.font_get_glyph_offset(font_rid, size_key, index)
			var glyph_box: Rect2 = Rect2(Vector2(pen, 0.0) + offset + bearing, extent)
			ink = glyph_box if ink.size == Vector2.ZERO else ink.merge(glyph_box)
		pen += float(glyph["advance"])
	return ink


## Returns the box `label`'s ink fills, in the label's pixels, before any rotation. With
## `outlined`, the box includes the outline the font strokes at the label's outline size.
static func of_label(label: Label, outlined: bool = false) -> Rect2:
	var font: Font = label.get_theme_font("font")
	var px: int = label.get_theme_font_size("font_size")
	var outline: int = label.get_theme_constant("outline_size") if outlined else 0
	var line: TextLine = TextLine.new()
	line.add_string(label.text, font, px)
	var ink: Rect2 = box(line.get_rid(), outline)
	var offset: Vector2 = label.get_theme_stylebox("normal").get_offset()
	return Rect2(ink.position + offset + Vector2(0.0, font.get_ascent(px)), ink.size)
