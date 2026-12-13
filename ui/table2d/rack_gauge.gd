class_name RackGauge
extends RefCounted
## Builds a gauge's plate on the rack: the meter name and bar on the paper face inside the
## brass rim, each kept one pad from the rim's inner rule (measured by the painted ink, not
## the glyph box), so the name's ink and the bar share a left edge. The plate keeps its
## width and, while the bar stays at least `bar_least` tall, its height; otherwise it grows
## about its middle.


## A plate with the name `words` above `bar`, inset by the painted rim.
static func plate(words: String, bar: Control) -> PanelContainer:
	var label: Label = ScreenKit.eyebrow(words)
	label.add_theme_color_override("font_color", ScreenKit.INK)
	var holder: PanelContainer = RoomKit.panel(
		RoomParts.LABEL, RoomShadow.Kind.STANDS, inset(label)
	)
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override("separation", 0)
	lines.add_child(label)
	lines.add_child(bar)
	# Align the name's ink, not its glyph box, with the bar's left edge.
	var bearing: float = ink_left(label)
	lines.sort_children.connect(func() -> void: label.position.x = -bearing)
	holder.add_child(lines)
	return holder


## Inset of the plate's paper face (where the rim's inner rule ends) from each side of the
## plate box, in pixels: left, top, right, bottom.
static func face_inset() -> Vector4:
	var part: RoomPart = RoomKit.part(RoomParts.LABEL)
	return (TableDesk.DESK.plate_face - part.bleed) * part.drawn


## The plate's content inset: one pad from the face at the sides and bottom, and at the top
## enough to put the name's ink one pad below the face's top.
static func inset(label: Label) -> Vector4:
	var face: Vector4 = face_inset()
	var pad: float = TableDesk.DESK.plate_pad
	var top_inset: float = maxf(face.y + pad - ink_top(label), 0.0)
	return Vector4(face.x + pad, top_inset, face.z + pad, face.w + pad)


## Distance from the top of the label's box to the top of its ink, in the theme's eyebrow
## font, so it can be known before the label is shown.
static func ink_top(label: Label) -> float:
	var font: Font = CommonsTheme.MEDIUM
	var px: int = TextSize.px(CommonsTheme.STYLE.eyebrow_size)
	var line: TextLine = TextLine.new()
	line.add_string(label.text.to_upper() if label.uppercase else label.text, font, px)
	return font.get_ascent(px) + TypeInk.box(line.get_rid()).position.y


## Distance from the left of the label's box to the left of its ink, in the theme's eyebrow
## font: the first half-inked column of the first glyph's rendered image (TypeInk.box reads
## a pixel or two further left).
static func ink_left(label: Label) -> float:
	var font: Font = CommonsTheme.MEDIUM
	var px: int = TextSize.px(CommonsTheme.STYLE.eyebrow_size)
	var line: TextLine = TextLine.new()
	line.add_string(label.text.to_upper() if label.uppercase else label.text, font, px)
	var server: TextServer = TextServerManager.get_primary_interface()
	var glyphs: Array[Dictionary] = server.shaped_text_get_glyphs(line.get_rid())
	if glyphs.is_empty():
		return 0.0
	var glyph: Dictionary = glyphs[0]
	var face: RID = glyph["font_rid"]
	var at_size: Vector2i = Vector2i(int(glyph["font_size"]), 0)
	var index: int = glyph["index"]
	var uv: Rect2 = server.font_get_glyph_uv_rect(face, at_size, index)
	var texture_index: int = server.font_get_glyph_texture_idx(face, at_size, index)
	var image: Image = server.font_get_texture_image(face, at_size, texture_index)
	var glyph_origin: Vector2 = glyph["offset"]
	var glyph_left: float = glyph_origin.x + server.font_get_glyph_offset(face, at_size, index).x
	var column_width: float = (
		server.font_get_glyph_size(face, at_size, index).x / maxf(uv.size.x, 1.0)
	)
	for column: int in int(uv.size.x):
		for row: int in int(uv.size.y):
			var texel: Vector2i = Vector2i(int(uv.position.x) + column, int(uv.position.y) + row)
			if image.get_pixelv(texel).a >= 0.5:
				return glyph_left + column * column_width
	return glyph_left


## Extra bar size (x width, y height) from insetting the plate by paint instead of the
## label inset; negative where the pads take more than the inset did.
static func room_of(holder: PanelContainer) -> Vector2:
	var old_inset: Vector4 = RoomKit.ROOM.label_inset
	var box: StyleBox = holder.get_theme_stylebox("panel")
	return Vector2(
		old_inset.x + old_inset.z - box.content_margin_left - box.content_margin_right,
		old_inset.y + old_inset.w - box.content_margin_top - box.content_margin_bottom
	)


## Bar size in `holder`: `base` adjusted by room_of(), at least `bar_least` tall, and
## taller by whatever makes the plate a whole number of pixels tall.
static func bar_size(holder: PanelContainer, base: Vector2) -> Vector2:
	var result: Vector2 = base + room_of(holder)
	result.y = maxf(result.y, TableDesk.DESK.bar_least)
	var plate_height: float = _pads_tall(holder) + result.y
	result.y += ceilf(plate_height) - plate_height
	return result


## Height of a meter's plate: name, bar and pads. The Menu and Skip plates match it
## (RackLine.plate_size).
static func meter_tall() -> float:
	var words: String = TranslationServer.translate("meter." + RunCorrections.FAMINE)
	var holder: PanelContainer = RackGauge.plate(words, Control.new())
	var plate_height: float = _pads_tall(holder) + bar_size(holder, TableDesk.DESK.meter_bar).y
	holder.free()
	return plate_height


## Height of a plate's pads and name, without its bar.
static func _pads_tall(holder: PanelContainer) -> float:
	var box: StyleBox = holder.get_theme_stylebox("panel")
	var name_height: float = CommonsTheme.MEDIUM.get_height(
		TextSize.px(CommonsTheme.STYLE.eyebrow_size)
	)
	return box.content_margin_top + name_height + box.content_margin_bottom
