class_name RackGauge
extends RefCounted
## A gauge's plate on the rack (ADR 0046): its name and its bar on the paper face inside
## the brass rim, kept one pad from the rim's painted inner rule on every side, by paint:
## the bar's left, right and foot, and the name's ink at the top, the name's own gap
## between it and the bar. The plate keeps the size and place it had with the label's
## inset; what the tighter pads give, the bar takes, wider and thinner.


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


## What a plate inset by paint gives its bar over one inset by the label's inset: width
## across, and height down, less where the pads take more than the inset did.
static func room_of(holder: PanelContainer) -> Vector2:
	var was: Vector4 = RoomKit.ROOM.label_inset
	var box: StyleBox = holder.get_theme_stylebox("panel")
	return Vector2(
		was.x + was.z - box.content_margin_left - box.content_margin_right,
		was.y + was.w - box.content_margin_top - box.content_margin_bottom
	)
