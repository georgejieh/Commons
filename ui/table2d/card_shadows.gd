class_name CardShadows
extends Control
## The contact shadow of each card lying on the desk glass (ADR 0046): drawn under the
## cards of one holder, the trick, the hand or the Cadre board, each in its card's own
## place and turn, a little down from it as the room's light falls, as faint as the card.
## It lies under the holder and follows its cards as they move.

var _desk: DeskTop = TableDesk.DESK
var _over: Control
var _soft: StyleBoxFlat = StyleBoxFlat.new()


## Shadows for the cards held by over.
func _init(over: Control) -> void:
	_over = over
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_soft.bg_color = Color.TRANSPARENT
	_soft.set_corner_radius_all(4)


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if not _over.is_visible_in_tree():
		return
	var shade: Color = RoomKit.ROOM.shadow
	shade.a = minf(shade.a + RoomShadow.WORN * BowlGrime.wear(), 1.0)
	_soft.shadow_color = shade
	_soft.shadow_size = roundi(_desk.card_shadow_soft)
	var into: Transform2D = get_global_transform().affine_inverse()
	for child: Node in _over.get_children():
		var card: Control = child as Control
		if card == null or not card.visible or card.size == Vector2.ZERO:
			continue
		_soft.shadow_color.a = shade.a * card.modulate.a
		draw_set_transform_matrix(into * card.get_global_transform())
		var rect: Rect2 = Rect2(_desk.card_shadow_drop, card.size).grow(-_desk.card_shadow_soft)
		draw_style_box(_soft, rect)
	draw_set_transform_matrix(Transform2D.IDENTITY)
