class_name ClipCheck
extends RefCounted
## Layout check for a tree of controls. Every visible control must be on screen, no text may
## be wider or taller than its box, no text may be below the least text size, and no text
## may overlap its paper's printed border. Inside a ScrollContainer only width counts.

## Window sizes a layout test runs at: 16:9 and the Steam Deck's 16:10.
const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1280, 800)]
## Sub-pixel rounding allowance in canvas pixels.
const SLACK: float = 1.0
## Distance in pixels from a paper sheet's edge inside which text must stay.
const PAPER_LINES: float = 18.0


## Checks `node` and everything under it, adding each problem to `problems`. `context`
## prefixes each message.
static func check(
	node: Node, context: String, problems: PackedStringArray, scrolled: bool = false
) -> void:
	var control: Control = node as Control
	if control != null:
		if not control.is_visible_in_tree():
			return
		_check_control(control, context, problems, scrolled)
	var is_scrolled: bool = scrolled or node is ScrollContainer
	for child: Node in node.get_children():
		check(child, context, problems, is_scrolled)


static func _check_control(
	control: Control, context: String, problems: PackedStringArray, scrolled: bool
) -> void:
	var visible: Rect2 = control.get_viewport().get_visible_rect().grow(SLACK)
	var rect: Rect2 = control.get_global_rect()
	var drawn: bool = rect.size.x > 0.0 and rect.size.y > 0.0 and control.modulate.a > 0.0
	var offscreen: bool = not visible.encloses(rect) and not _is_backdrop(control)
	var path: NodePath = control.get_path()
	if drawn and offscreen and not scrolled:
		problems.append("%s: %s at %s" % [context, path, rect])
	var overflow: float = text_overflow(control)
	if overflow > SLACK:
		problems.append("%s: %s text %.0f px too wide" % [context, path, overflow])
	if not scrolled and hidden_lines(control) > 0:
		problems.append("%s: %s hides %d lines" % [context, path, hidden_lines(control)])
	var font_size: int = read_size(control)
	if font_size > 0 and font_size < TextSize.PARAMS.least_text_px:
		problems.append("%s: %s set at %d px" % [context, path, font_size])
	var on_border: float = 0.0 if scrolled else border_overlap(control)
	if on_border > SLACK:
		var words: String = shown_text(control).left(24)
		problems.append(
			"%s: %s '%s' is %.0f px onto its paper's border" % [context, path, words, on_border]
		)


## Returns how far a control's text box reaches past PAPER_LINES inside the nearest paper
## sheet's edge, or 0.
static func border_overlap(control: Control) -> float:
	if read_size(control) == 0 or control is Button:
		return 0.0
	var paper: Control = _paper_under(control)
	if paper == null:
		return 0.0
	var text_area: Rect2 = _drawn(paper).grow(-PAPER_LINES)
	var box: Rect2 = _drawn(control)
	var overlap: float = maxf(text_area.position.x - box.position.x, box.end.x - text_area.end.x)
	overlap = maxf(
		overlap, maxf(text_area.position.y - box.position.y, box.end.y - text_area.end.y)
	)
	return maxf(overlap, 0.0)


## Returns the nearest ancestor panel styled as a paper sheet (a ticket button's smaller
## border does not count), or null.
static func _paper_under(control: Control) -> Control:
	var node: Node = control.get_parent()
	while node != null:
		var panel: PanelContainer = node as PanelContainer
		if panel != null:
			var style: StyleBoxTexture = panel.get_theme_stylebox("panel") as StyleBoxTexture
			var sheet: bool = (
				style != null
				and style.get_texture_margin(SIDE_LEFT) >= CommonsTheme.SHEET_BORDER - 0.5
			)
			if sheet:
				return panel
		node = node.get_parent()
	return null


## A control's box in global space, scale included.
static func _drawn(control: Control) -> Rect2:
	var global_transform: Transform2D = control.get_global_transform()
	return Rect2(global_transform.origin, control.size * global_transform.get_scale())


## Returns how far single-line text runs past its control's width, or 0.
static func text_overflow(control: Control) -> float:
	var label: Label = control as Label
	if (
		label != null
		and label.autowrap_mode == TextServer.AUTOWRAP_OFF
		and not label.text.is_empty()
	):
		var font: Font = label.get_theme_font("font")
		var font_size: int = label.get_theme_font_size("font_size")
		var width: float = 0.0
		for line: String in label.text.split("\n"):
			width = maxf(
				width, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			)
		return width - label.size.x
	var button: Button = control as Button
	if button != null and not button.text.is_empty() and not button.clip_text:
		return button.get_combined_minimum_size().x - button.size.x
	return 0.0


## Returns how many lines of wrapped text the box cuts off: for a label, lines past those
## it shows; for rich text, 1 if the content is taller than the box.
static func hidden_lines(control: Control) -> int:
	var label: Label = control as Label
	if (
		label != null
		and label.autowrap_mode != TextServer.AUTOWRAP_OFF
		and not label.text.is_empty()
	):
		return maxi(label.get_line_count() - label.get_visible_line_count(), 0)
	var rich: RichTextLabel = control as RichTextLabel
	if rich != null and not rich.get_parsed_text().is_empty():
		return 1 if rich.get_content_height() > rich.size.y + SLACK else 0
	return 0


## Returns the text a label prints, or "" for other controls.
static func shown_text(control: Control) -> String:
	if control is Label:
		return (control as Label).text
	if control is RichTextLabel:
		return (control as RichTextLabel).get_parsed_text()
	return ""


## Returns the font size of a control's text, or 0 if it prints none.
static func read_size(control: Control) -> int:
	var label: Label = control as Label
	if label != null and not label.text.is_empty():
		return label.get_theme_font_size("font_size")
	var button: Button = control as Button
	if button != null and not button.text.is_empty():
		return button.get_theme_font_size("font_size")
	var rich: RichTextLabel = control as RichTextLabel
	if rich != null and not rich.get_parsed_text().is_empty():
		return rich.get_theme_font_size("normal_font_size")
	return 0


## Full-screen art and the offscreen card pool may extend past the screen edges.
static func _is_backdrop(control: Control) -> bool:
	if control is TextureRect or control is ColorRect or control is TitlePoster:
		return true
	return control.get_global_rect().position.x < -1000.0
