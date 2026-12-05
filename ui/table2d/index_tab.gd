class_name IndexTab
extends RefCounted
## The Rules booklet's index tabs (ADR 0046): paper tabs standing on the cover's top edge,
## their round tops over the cloth and their feet run down over it to the page, so each is
## joined to the book. The open part's tab is the page's own paper and stands taller; the
## others are a shade darker, a little behind.


## Dresses tab as an index tab in each of its states.
static func dress(tab: Button) -> void:
	var desk: DeskTop = TableDesk.DESK
	var paper: Color = RoomKit.paper()
	var behind: StyleBoxFlat = _tab(paper.darkened(0.14), desk.cover)
	var open: StyleBoxFlat = _tab(paper, desk.cover)
	open.expand_margin_top = 4.0
	for state: String in ["normal", "hover", "disabled", "focus"]:
		tab.add_theme_stylebox_override(state, behind)
	tab.add_theme_stylebox_override("hover", _tab(paper.darkened(0.06), desk.cover))
	for state: String in ["pressed", "hover_pressed"]:
		tab.add_theme_stylebox_override(state, open)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		tab.add_theme_color_override(state, ScreenKit.INK)
	tab.add_theme_color_override("font_hover_pressed_color", ScreenKit.INK)


static func _tab(fill: Color, foot: float) -> StyleBoxFlat:
	var made: StyleBoxFlat = StyleBoxFlat.new()
	made.bg_color = fill
	made.border_color = TableDesk.DESK.page_edge
	made.set_border_width_all(1)
	made.border_width_bottom = 0
	made.corner_radius_top_left = 6
	made.corner_radius_top_right = 6
	made.content_margin_left = 14.0
	made.content_margin_right = 14.0
	made.content_margin_top = 6.0
	made.content_margin_bottom = 6.0
	# Run down over the cover to the page.
	made.expand_margin_bottom = foot
	return made
