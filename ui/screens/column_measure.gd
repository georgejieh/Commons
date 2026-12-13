class_name ColumnMeasure
extends RefCounted
## Measures the height of a column of labels and other controls before layout, using the fonts
## for wrapping labels, so a fixed-size paper can choose its text sizes first.


## Returns the height of `column` with wrapping labels laid out at `width`: its children and
## the gaps between them, without padding.
static func height(column: VBoxContainer, width: float) -> float:
	var total: float = 0.0
	var gap: float = float(column.get_theme_constant("separation"))
	for child: Node in column.get_children():
		var piece: Control = child as Control
		var label: Label = piece as Label
		if label != null and label.autowrap_mode != TextServer.AUTOWRAP_OFF:
			total += wrapped_height(label, width) + gap
		else:
			total += piece.get_combined_minimum_size().y + gap
	return total - gap


## Returns the height of `label` wrapping between words at `width`, measured from its font.
static func wrapped_height(label: Label, width: float) -> float:
	var font: Font = label.get_theme_font("font")
	var font_size: int = label.get_theme_font_size("font_size")
	var spacing: float = float(label.get_theme_constant("line_spacing"))
	var flags: int = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
	var block: Vector2 = font.get_multiline_string_size(
		label.text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size, -1, flags
	)
	var rows: int = maxi(roundi(block.y / font.get_height(font_size)), 1)
	return rows * font.get_height(font_size) + (rows - 1) * spacing
