class_name RackGauge
extends RefCounted
## A gauge's plate on the rack (ADR 0046): its name and its bar on the paper face inside
## the brass rim, kept one pad from the rim's painted inner rule on every side, by paint:
## the bar's left, right and foot, and the name's ink at the top, the name's own gap
## between it and the bar. The pad clears the rim's rivets, so the name's ink and the bar
## share a left edge one pad in (fix 16; the ink, not the first letter's box, since fix
## 17). The plate keeps the width it had with the label's
## inset, the bar giving what the pads take; it keeps its height too while the bar stays
## bar_least tall or more, and grows, about its middle on the rack, by what keeps it so.


## A plate holding words over bar, its inset by paint.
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
	# The name's ink, not its first letter's side bearing, stands on the bar's left edge.
	var bearing: float = ink_left(label)
	lines.sort_children.connect(func() -> void: label.position.x = -bearing)
	holder.add_child(lines)
	return holder


## The plate's paper face, where the brass rim's inner rule ends, in from each side of the
## plate's box in pixels: left, top, right, bottom.
static func face_inset() -> Vector4:
	var part: RoomPart = RoomKit.part(RoomParts.LABEL)
	return (TableDesk.DESK.plate_face - part.bleed) * part.drawn


## The plate's inset round its name and bar: one pad in from the face at the sides and
## the foot, and at the top as far as puts the name's ink one pad under the face's top.
static func inset(label: Label) -> Vector4:
	var face: Vector4 = face_inset()
	var pad: float = TableDesk.DESK.plate_pad
	var top: float = maxf(face.y + pad - ink_top(label), 0.0)
	return Vector4(face.x + pad, top, face.z + pad, face.w + pad)


## How far down the label's box its ink starts, in the eyebrow's type as the theme sets
## it (RackLine.plate_size reads the same), so it is known before the label is shown.
static func ink_top(label: Label) -> float:
	var font: Font = CommonsTheme.MEDIUM
	var px: int = TextSize.px(CommonsTheme.STYLE.eyebrow_size)
	var line: TextLine = TextLine.new()
	line.add_string(label.text.to_upper() if label.uppercase else label.text, font, px)
	return font.get_ascent(px) + TypeInk.box(line.get_rid()).position.y


## How far right of the label's box its ink starts, in the eyebrow's type as the theme
## sets it: the first column of the first letter's rendered glyph that is half inked, so
## by paint and not by the glyph's padded box (TypeInk.box reads a pixel or two left).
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
	var sheet: int = server.font_get_glyph_texture_idx(face, at_size, index)
	var image: Image = server.font_get_texture_image(face, at_size, sheet)
	var shift: Vector2 = glyph["offset"]
	var from: float = shift.x + server.font_get_glyph_offset(face, at_size, index).x
	var step: float = server.font_get_glyph_size(face, at_size, index).x / maxf(uv.size.x, 1.0)
	for column: int in int(uv.size.x):
		for row: int in int(uv.size.y):
			var texel: Vector2i = Vector2i(int(uv.position.x) + column, int(uv.position.y) + row)
			if image.get_pixelv(texel).a >= 0.5:
				return from + column * step
	return from


## What a plate inset by paint gives its bar over one inset by the label's inset: width
## across, and height down, less where the pads take more than the inset did.
static func room_of(holder: PanelContainer) -> Vector2:
	var was: Vector4 = RoomKit.ROOM.label_inset
	var box: StyleBox = holder.get_theme_stylebox("panel")
	return Vector2(
		was.x + was.z - box.content_margin_left - box.content_margin_right,
		was.y + was.w - box.content_margin_top - box.content_margin_bottom
	)


## The bar's size in holder: base with what the plate's pads give or take (room_of), at
## least bar_least tall, and as much taller again as stands the plate a whole pixel tall.
static func bar_size(holder: PanelContainer, base: Vector2) -> Vector2:
	var made: Vector2 = base + room_of(holder)
	made.y = maxf(made.y, TableDesk.DESK.bar_least)
	var tall: float = _pads_tall(holder) + made.y
	made.y += ceilf(tall) - tall
	return made


## How tall a meter's plate stands: its name, its bar and the pads round them. Menu's plate
## and Skip's stand as tall (RackLine.plate_size).
static func meter_tall() -> float:
	var words: String = TranslationServer.translate("meter." + RunCorrections.FAMINE)
	var holder: PanelContainer = RackGauge.plate(words, Control.new())
	var tall: float = _pads_tall(holder) + bar_size(holder, TableDesk.DESK.meter_bar).y
	holder.free()
	return tall


## How tall a plate's pads and name stand, without its bar.
static func _pads_tall(holder: PanelContainer) -> float:
	var box: StyleBox = holder.get_theme_stylebox("panel")
	var name_tall: float = CommonsTheme.MEDIUM.get_height(
		TextSize.px(CommonsTheme.STYLE.eyebrow_size)
	)
	return box.content_margin_top + name_tall + box.content_margin_bottom
