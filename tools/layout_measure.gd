class_name LayoutMeasure
extends RefCounted
## Measurements for the layout audit: the screen rect a text occupies, whether its own box
## cuts it off, and the size its type is drawn at.

## Pixels a text may run past its box before it counts as cut off.
const SLACK: float = 2.0


## Returns the screen rect of a text's ink, estimated from its font and alignment.
static func text_box(control: Control) -> Rect2:
	var label: Label = control as Label
	if label == null:
		var rich: RichTextLabel = control as RichTextLabel
		var content_height: float = control.size.y
		if rich != null:
			content_height = minf(content_height, float(rich.get_content_height()))
		return global_rect(control, Rect2(Vector2.ZERO, Vector2(control.size.x, content_height)))
	var font: Font = label.get_theme_font("font")
	var font_size: int = label.get_theme_font_size("font_size")
	var wrap_width: float = -1.0 if label.autowrap_mode == TextServer.AUTOWRAP_OFF else label.size.x
	var block: Vector2 = font.get_multiline_string_size(
		label.text, HORIZONTAL_ALIGNMENT_LEFT, wrap_width, font_size
	)
	block = Vector2(minf(block.x, label.size.x), minf(block.y, label.size.y))
	var offset: Vector2 = Vector2.ZERO
	if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
		offset.x = (label.size.x - block.x) / 2.0
	elif label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		offset.x = label.size.x - block.x
	if label.vertical_alignment == VERTICAL_ALIGNMENT_CENTER:
		offset.y = (label.size.y - block.y) / 2.0
	elif label.vertical_alignment == VERTICAL_ALIGNMENT_BOTTOM:
		offset.y = label.size.y - block.y
	return global_rect(control, Rect2(offset, block))


## Returns why a text is cut off by its own box, or "" if it is whole.
static func cut(control: Control) -> String:
	var label: Label = control as Label
	if label != null:
		var lines: int = label.get_line_count()
		var shown: int = label.get_visible_line_count()
		if shown < lines:
			return "shows %d of %d lines" % [shown, lines]
		if label.autowrap_mode == TextServer.AUTOWRAP_OFF and label.clip_text:
			var font: Font = label.get_theme_font("font")
			var label_width: float = (
				font
				. get_string_size(
					label.text,
					HORIZONTAL_ALIGNMENT_LEFT,
					-1,
					label.get_theme_font_size("font_size")
				)
				. x
			)
			if label_width > label.size.x + SLACK:
				return "needs %d px, has %d" % [roundi(label_width), roundi(label.size.x)]
		return ""
	var rich: RichTextLabel = control as RichTextLabel
	if rich != null and not rich.scroll_active and not rich.fit_content:
		var content_height: int = rich.get_content_height()
		if content_height > rich.size.y + SLACK:
			return "needs %d px of height, has %d" % [content_height, roundi(rich.size.y)]
	var button: Button = control as Button
	if button != null and button.clip_text:
		var button_font: Font = button.get_theme_font("font")
		var button_width: float = (
			button_font
			. get_string_size(
				button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")
			)
			. x
		)
		if button_width > button.size.x + SLACK:
			return "needs %d px, has %d" % [roundi(button_width), roundi(button.size.x)]
	return ""


## Returns the type size as drawn, scale included, or 0 for a text with no single size.
static func type_size(control: Control) -> float:
	var size_name: String = "font_size"
	if control is RichTextLabel:
		size_name = "normal_font_size"
	var scale: Vector2 = control.get_global_transform().get_scale()
	return control.get_theme_font_size(size_name) * minf(scale.x, scale.y)


## Returns `rect`, given in `control`'s local space, in screen space.
static func global_rect(control: Control, rect: Rect2) -> Rect2:
	return control.get_global_transform() * rect
