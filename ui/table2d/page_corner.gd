class_name PageCorner
extends Button
## A turned-up corner at a foot of the Rules booklet's pages (ADR 0046), the pager: the
## corner of the page lifted off the next, its underside showing, with an arrow on it.
## Where there is no page to turn to, the corner lies flat and shows only a faint arrow,
## so a dead end reads as one. It lifts a little further under the hand or the focus.

## The arrows, back and on.
const ARROWS: PackedStringArray = ["<", ">"]
## How much of the ink the arrow keeps on a corner lying flat.
const DEAD_INK: float = 0.25

## -1 turns back a spread, 1 turns on.
var step: int = 1
var _desk: DeskTop = TableDesk.DESK


func _init(turns: int) -> void:
	step = turns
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
	# The corner's point: bottom left for back, bottom right for on.
	var tip: Vector2 = Vector2(0.0 if step < 0 else side, side)
	var font: Font = ScreenKit.DISPLAY_BOLD
	var px: int = TextSize.px(CheatSheet.TAB_SIZE)
	var ink: Color = ScreenKit.INK
	if disabled:
		_arrow(font, px, Color(ink, ink.a * DEAD_INK))
		return
	var lift: float = side * (0.8 if is_hovered() else 0.7)
	var inward: float = 1.0 if step < 0 else -1.0
	var along: Vector2 = tip + Vector2(inward * lift, 0.0)
	var up: Vector2 = tip - Vector2(0.0, lift)
	# The page under the lifted corner, and the corner's shadow on it.
	draw_colored_polygon([tip, along, up], RoomKit.paper().darkened(0.12))
	var fold: Vector2 = (along + up) / 2.0
	var toward_tip: Vector2 = (tip - fold).normalized() * 6.0
	draw_colored_polygon([along, up, fold + toward_tip], Color(0, 0, 0, 0.25))
	# The corner turned up: its underside, a shade darker than the page, over the fold.
	var turned: Vector2 = along + up - tip
	draw_colored_polygon([along, up, turned], RoomKit.paper().darkened(0.06))
	draw_polyline([along, turned, up], _desk.page_edge, 1.0, true)
	_arrow(font, px, ink, (along + up + turned) / 3.0)


func _arrow(font: Font, px: int, ink: Color, at: Vector2 = Vector2.ZERO) -> void:
	var centre: Vector2 = size / 2.0 if at == Vector2.ZERO else at
	var arrow: String = ARROWS[0 if step < 0 else 1]
	var wide: float = font.get_string_size(arrow, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var foot: float = centre.y + (font.get_ascent(px) - font.get_descent(px)) / 2.0
	draw_string(
		font, Vector2(centre.x - wide / 2.0, foot), arrow, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink
	)


## True while the corner is drawn turned up, for tests.
func turned_up() -> bool:
	return not disabled
