class_name PageCorner
extends Button
## Page-turn button drawn as a turned-up corner at the foot of a Rules booklet page, with an
## arrow on its underside. When there is no page to turn to it is drawn flat with no arrow.
## The corner lifts further on hover.

## Arrow glyphs for turning back and on.
const ARROWS: PackedStringArray = ["<", ">"]
## Turn direction: -1 turns back a spread, 1 turns on.
var step: int = 1
var _desk: DeskTop = TableDesk.DESK


func _init(direction: int) -> void:
	step = direction
	flat = true
	focus_mode = Control.FOCUS_NONE
	tooltip_text = tr("rules.turn_tip")
	var side: float = _desk.page_corner
	custom_minimum_size = Vector2(side, side)
	size = custom_minimum_size
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _draw() -> void:
	var side: float = size.x
	if side < 2.0:
		return
	# The corner point: bottom left for back, bottom right for on.
	var tip: Vector2 = Vector2(0.0 if step < 0 else side, side)
	if disabled:
		return
	var lift: float = side * (0.8 if is_hovered() else 0.7)
	var inward: float = 1.0 if step < 0 else -1.0
	var along: Vector2 = tip + Vector2(inward * lift, 0.0)
	var up: Vector2 = tip - Vector2(0.0, lift)
	# The page under the lifted corner, with the corner's shadow.
	draw_colored_polygon([tip, along, up], RoomKit.paper().darkened(0.12))
	var fold: Vector2 = (along + up) / 2.0
	var toward_tip: Vector2 = (tip - fold).normalized() * 6.0
	draw_colored_polygon([along, up, fold + toward_tip], Color(0, 0, 0, 0.25))
	# The turned-up corner's underside, slightly darker than the page.
	var turned_tip: Vector2 = along + up - tip
	draw_colored_polygon([along, up, turned_tip], underside())
	draw_polyline([along, turned_tip, up], _desk.page_edge, 1.0, true)
	var px: int = TextSize.px(CheatSheet.SMALL_SIZE)
	_arrow(ScreenKit.DISPLAY_BOLD, px, ScreenKit.INK, (along + up + turned_tip) / 3.0)


## Colour of the turned corner's underside, the background of its arrow.
static func underside() -> Color:
	return RoomKit.paper().darkened(0.06)


## Font size of the arrow: the running head's size.
static func arrow_px() -> int:
	return TextSize.px(CheatSheet.SMALL_SIZE)


func _arrow(font: Font, px: int, ink: Color, centre: Vector2) -> void:
	var arrow: String = ARROWS[0 if step < 0 else 1]
	var arrow_width: float = font.get_string_size(arrow, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var baseline_y: float = centre.y + (font.get_ascent(px) - font.get_descent(px)) / 2.0
	draw_string(
		font,
		Vector2(centre.x - arrow_width / 2.0, baseline_y),
		arrow,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		px,
		ink
	)


## True while the corner is drawn turned up (not disabled), for tests.
func turned_up() -> bool:
	return not disabled
