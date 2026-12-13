class_name BuyItem
extends RefCounted
## One card for sale on a shop stall: the card's face as the table draws it, plus a Buy ticket
## showing the price, why it cannot be bought, or that the place is sold. Black market plot
## cards show at full size over their tickets; the state store's deck cards show small beside
## theirs. A stall keeps one per offer.

## Scene the card face is made from, the same one the table uses.
const CARD_SCENE: PackedScene = preload("res://ui/cards/card_view.tscn")

## The card face; it shows the card once the item is dressed.
var view: CardView = CARD_SCENE.instantiate()
## The Buy ticket; disabled and reading "Sold" until the item is dressed.
var buy: Button = RoomKit.tag_button(RoomKit.ROOM.small_tag_inset)


## Builds the item in `row` so the face is in the tree before it shows `card`, which may be
## null for a place sold this visit. At `scale` 1.0 the face sits over a ticket as wide as the
## face. Otherwise the face sits in a rack beside the ticket, scaled from its corner to fill a
## place of its scaled size, with `gap` pixels between them.
func _init(row: Container, card: CardInstance, scale: float, gap: int) -> void:
	var is_over: bool = is_equal_approx(scale, 1.0)
	var item: BoxContainer
	if is_over:
		item = VBoxContainer.new()
	else:
		item = HBoxContainer.new()
	item.add_theme_constant_override("separation", gap)
	row.add_child(item)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buy.text = TranslationServer.translate("store.sold")
	if is_over:
		_stand_over(item, card)
	else:
		_stand_beside(item, card, scale)
	buy.add_theme_font_size_override("font_size", TextSize.px(CounterPanel.BUY_SIZE))
	buy.disabled = true
	item.add_child(buy)


## Puts the face over the ticket, centred and at the table's proportions even if the ticket is
## wider. A sold place keeps its space with the face hidden.
func _stand_over(item: BoxContainer, card: CardInstance) -> void:
	view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	view.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	item.add_child(view)
	view.bind(card)
	view.visible = true
	view.modulate.a = 1.0 if card != null else 0.0
	buy.custom_minimum_size = Vector2(view.custom_minimum_size.x, 0)


## Puts the face in a rack of its scaled size, which keeps the space when the place is sold.
func _stand_beside(item: BoxContainer, card: CardInstance, scale: float) -> void:
	var holder: CardRack = CardRack.new()
	holder.custom_minimum_size = (view.custom_minimum_size * scale).floor()
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	item.add_child(holder)
	holder.add_child(view)
	holder.add_lip()
	view.bind(card)
	view.pivot_offset = Vector2.ZERO
	view.scale = Vector2.ONE * scale
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
