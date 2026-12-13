class_name CardShadows
extends Control
## Contact shadow of each card lying on the desk glass, drawn under the cards of one holder
## (the trick, the hand or the Cadre board). Each shadow follows its card's position and turn,
## offset down as the room's light falls and as faint as the card.

var _desk: DeskTop = TableDesk.DESK
var _over: Control
var _soft: StyleBoxFlat = StyleBoxFlat.new()


## Creates shadows for the cards held by `holder`.
func _init(holder: Control) -> void:
	_over = holder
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
	var to_local: Transform2D = get_global_transform().affine_inverse()
	for child: Node in _over.get_children():
		var card: Control = child as Control
		if card == null or not card.visible or card.size == Vector2.ZERO:
			continue
		_soft.shadow_color.a = shade.a * card.modulate.a
		draw_set_transform_matrix(to_local * card.get_global_transform())
		var rect: Rect2 = Rect2(_desk.card_shadow_drop, card.size).grow(-_desk.card_shadow_soft)
		draw_style_box(_soft, rect)
	draw_set_transform_matrix(Transform2D.IDENTITY)
