class_name PageFit
extends RefCounted
## Makes room on a page built by ScreenKit.page at larger text sizes: it shrinks the margin
## first, then the gaps between rows, each down to a minimum.

## Smallest page margin, in pixels, when the page would otherwise overflow.
const LEAST_PAGE_MARGIN: int = 24
## Smallest share of the full row gap that the gaps shrink to.
const LEAST_GAP_SHARE: float = 0.5
## Meta key under which a column stores its full row gap, so shrinking can be undone.
const FULL_GAP: StringName = &"full_gap"


## Shrinks the page's `margin`, then the row gaps of `column`, just enough for the content to
## fit `root`, never below LEAST_PAGE_MARGIN and LEAST_GAP_SHARE. A page that fits keeps its
## full margin and gaps.
static func give_way(root: Control, margin: MarginContainer, column: VBoxContainer) -> void:
	if root.size.x <= 0.0 or root.size.y <= 0.0:
		return
	if not column.has_meta(FULL_GAP):
		column.set_meta(FULL_GAP, column.get_theme_constant("separation"))
	var full_gap: int = column.get_meta(FULL_GAP)
	var gaps: int = maxi(_shown_rows(column) - 1, 0)
	var current_gap: int = column.get_theme_constant("separation")
	var content_size: Vector2 = column.get_combined_minimum_size()
	var content_height: float = content_size.y - current_gap * gaps
	var side_margin: int = _room(root.size.x - content_size.x)
	var top_margin: int = _room(root.size.y - content_height - full_gap * gaps)
	var gap: int = full_gap
	if gaps > 0 and top_margin == LEAST_PAGE_MARGIN:
		var spare: float = (root.size.y - content_height - LEAST_PAGE_MARGIN * 2.0) / gaps
		var least_gap: int = ceili(full_gap * LEAST_GAP_SHARE)
		gap = clampi(floori(spare), least_gap, full_gap)
	_set_constant(margin, "margin_left", side_margin)
	_set_constant(margin, "margin_right", side_margin)
	_set_constant(margin, "margin_top", top_margin)
	_set_constant(margin, "margin_bottom", top_margin)
	_set_constant(column, "separation", gap)


static func _room(spare: float) -> int:
	return clampi(floori(spare / 2.0), LEAST_PAGE_MARGIN, ScreenKit.PAGE_MARGIN)


static func _shown_rows(column: VBoxContainer) -> int:
	var rows: int = 0
	for child: Node in column.get_children():
		if child is Control and (child as Control).visible:
			rows += 1
	return rows


# Skips the override when the value is unchanged, so the layout can settle.
static func _set_constant(control: Control, constant: String, value: int) -> void:
	if control.get_theme_constant(constant) != value:
		control.add_theme_constant_override(constant, value)
