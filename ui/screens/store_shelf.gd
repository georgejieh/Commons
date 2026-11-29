class_name StoreShelf
extends Control
## A shop's back shelf and its door (ADR 0044): under the plank a cubbyhole for each of the
## page's controls, and in the doorway the way on. The bell rerolls; the state store's
## curtain leads to the black market; the card box opens the deck; the state store's desk
## is an ink pad, and its cards for the deck stand in the last cubbyhole; the black market
## has its upgrades there. The row is as wide as the wall, and its labels fit down, never
## under Standard, when the words need more (ADR 0034). The door is first in the tree, so
## it keeps its place in the focus order; it stands outside this row's own box.

## Rerolls the Cadres on the counter, at the price it shows.
var reroll: PropButton = PropButton.new(
	RoomParts.BELL, RoomParts.BELL_PRESSED, PropButton.Opens.ON_PRESS
)
## The way on, or in the black market the way back: the page's first button.
var door: RoomDoor
## The state store's way to the black market; the black market has none.
var curtain: PropButton = null
## Opens the deck sheet, read-only.
var deck: PropButton = PropButton.new(RoomParts.BOX, RoomParts.BOX_OPEN)
## The cubbyholes, in order.
var row: HBoxContainer = HBoxContainer.new()


## The shelf of the state store, or of the black market.
func _init(market: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	door = RoomDoor.new(tr("market.back" if market else "store.leave"), market)
	add_child(door)
	row.add_theme_constant_override("separation", 0)
	add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.minimum_size_changed.connect(_on_need_changed)
	_add(reroll)
	if not market:
		curtain = PropButton.new(RoomParts.CURTAIN, RoomParts.CURTAIN_OPEN)
		curtain.text = tr("market.open")
		_add(curtain)
	deck.text = tr("deck.open")
	_add(deck)
	item_rect_changed.connect(_on_moved)


func _ready() -> void:
	get_viewport().size_changed.connect(_on_moved)
	_on_moved()


func _get_minimum_size() -> Vector2:
	return Vector2(0.0, row.get_combined_minimum_size().y)


## Puts the state store's desk and its cards for the deck in the last cubbyholes.
func add_stalls(desk: PropButton, cards: HBoxContainer) -> void:
	_add(desk)
	var hole: PanelContainer = RoomKit.panel(
		RoomParts.CUBBY, RoomShadow.Kind.NONE, RoomKit.ROOM.rack_inset
	)
	hole.add_to_group(SlipPlacer.KEEP_CLEAR)
	hole.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.visibility_changed.connect(func() -> void: hole.visible = cards.visible)
	hole.add_child(cards)
	row.add_child(hole)


## Puts the black market's upgrades between the bell and the card box.
func add_upgrades(goods: MarketGoods) -> void:
	row.add_child(goods.upgrades)
	row.move_child(goods.upgrades, reroll.get_index() + 1)
	goods.shown.connect(fit)


## Sets the labels at the chosen text size, then the deck cards' price tags, or as far down
## as it takes for the row to stand between the wall's end and the doorway, never under
## Standard.
func fit() -> void:
	if size.x <= 0.0:
		return
	var labels: Array[Button] = []
	var tags: Array[Button] = []
	for button: Node in row.find_children("*", "Button", true, false):
		(labels if button is PropButton else tags).append(button as Button)
	_set_type(tags, TextSize.px(CounterPanel.BUY_SIZE))
	TextSize.fit(PropButton.WORDS_SIZE, PropButton.WORDS_SIZE, _fits.bind(labels))
	TextSize.fit(CounterPanel.BUY_SIZE, CounterPanel.BUY_SIZE, _fits.bind(tags))


func _fits(px: int, buttons: Array[Button]) -> bool:
	_set_type(buttons, px)
	return row.get_combined_minimum_size().x <= size.x


func _set_type(buttons: Array[Button], px: int) -> void:
	for button: Button in buttons:
		button.add_theme_font_size_override("font_size", px)


func _add(control: PropButton) -> void:
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)


func _on_need_changed() -> void:
	update_minimum_size()
	fit()


func _on_moved() -> void:
	if not is_inside_tree():
		return
	fit()
	door.stand(get_viewport_rect().size, position)
