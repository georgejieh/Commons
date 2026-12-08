class_name StoreShelf
extends Control
## A shop's back shelf and its door (ADR 0044): under the plank a cubbyhole for each of the
## page's controls, and in the doorway the way on. The bell rerolls; the state store's
## curtain leads to the black market; the card box opens the deck; the state store's desk
## is an ink pad, and its cards for the deck stand in the last cubbyhole; the black market
## has its upgrades there. The row is as wide as the wall, and its things, then its labels,
## fit down when the words need more, no word under Standard (ADR 0034). The door is first
## in the tree, so it keeps its place in the focus order; it stands outside this row's box.

## The height the cubbyholes could use: their things' at the tallest the row has width for.
signal wants(tall: float)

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
	cards.sort_children.connect(_centre_cards.bind(hole, cards))
	cards.visibility_changed.connect(func() -> void: hole.visible = cards.visible)
	hole.add_child(cards)
	row.add_child(hole)


## Puts the black market's upgrades between the bell and the card box.
func add_upgrades(goods: MarketGoods) -> void:
	row.add_child(goods.upgrades)
	row.move_child(goods.upgrades, reroll.get_index() + 1)
	goods.shown.connect(fit)


## Sets every word at the chosen text size and every thing as tall as the cubbyholes, then
## what is too wide for the wall down as far as it takes: the things first, so they cost the
## words nothing, then the labels, then the deck cards' price tags, no word under Standard.
## What width is over is shared out by what each needs.
func fit() -> void:
	if size.x <= 0.0:
		return
	var props: Array[Control] = []
	var tags: Array[Control] = []
	for button: Node in row.find_children("*", "Button", true, false):
		(props if button is PropButton else tags).append(button as Control)
	RoomKit.set_words(tags, CounterPanel.BUY_SIZE)
	RoomKit.set_words(props, PropButton.WORDS_SIZE)
	_fit_things(props)
	RoomKit.shrink_words(props, PropButton.WORDS_SIZE, _stands)
	RoomKit.shrink_words(tags, CounterPanel.BUY_SIZE, _stands)
	_share(row)
	# Trying words larger grows the things past their places; a fit run while the row sorts
	# has its own sort dropped, so the row sorts again after, or the bell lies over the
	# curtain until something else moves it.
	row.queue_sort.call_deferred()


## The things fill the cubbyholes' height, or as much of it as the row's width allows with
## every word at its size.
func _fit_things(props: Array[Control]) -> void:
	var room: StoreRoom = RoomKit.ROOM
	var boards: float = room.cubby_inset.y + room.cubby_inset.w
	var shapes: float = 0.0
	for prop: PropButton in props:
		prop.set_thing_tall(room.prop_height.y)
		shapes += prop.thing_shape()
	var over: float = maxf(row.get_combined_minimum_size().x - size.x, 0.0)
	var most: float = floorf(room.prop_height.y - over / maxf(shapes, 1.0))
	most = maxf(most, room.prop_height.x)
	wants.emit(most + boards)
	var tall: float = clampf(size.y - boards, room.prop_height.x, most)
	# Each piece rounds its least width, so the share above can leave the row a pixel over
	# the wall: the things give that pixel too, not the words.
	while true:
		for prop: PropButton in props:
			prop.set_thing_tall(tall)
		if _stands() or tall <= room.prop_height.x:
			return
		tall = maxf(tall - 1.0, room.prop_height.x)


## Shares a row's spare width among its pieces by the width each needs.
static func _share(holder: HBoxContainer) -> void:
	for child: Node in holder.get_children():
		var piece: Control = child as Control
		piece.size_flags_stretch_ratio = maxf(piece.get_combined_minimum_size().x, 1.0)
		if piece is HBoxContainer:
			_share(piece as HBoxContainer)


## True when the row stands between the wall's end and the doorway.
func _stands() -> bool:
	return row.get_combined_minimum_size().x <= size.x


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


## Stands the cards for the deck and their tags centred as one group between the
## cubbyhole's posts by paint, not by their boxes: the first card's rack reaches past its
## card on the left, and the last tag's paint ends inside its box on the right (fix 14:
## the group stood 4 px from one post and 11 from the other). The room inside the posts,
## rack_inset's two sides together, is shared so the paint's gaps to the posts match.
func _centre_cards(hole: PanelContainer, cards: HBoxContainer) -> void:
	var items: Array[Node] = cards.get_children()
	if items.is_empty():
		return
	var first: Control = items[0]
	var last: Control = items[items.size() - 1]
	var rack: CardRack = first.get_child(0) as CardRack
	var tag: Button = last.get_child(last.get_child_count() - 1) as Button
	var style: RoomBox = hole.get_theme_stylebox("panel") as RoomBox
	if rack == null or tag == null or style == null:
		return
	var label: RoomBox = tag.get_theme_stylebox("normal") as RoomBox
	if label == null:
		return
	var reach: float = -rack.painted().position.x
	var extent: Vector2 = tag.get_combined_minimum_size()
	var past: float = label.painted_rect(Rect2(Vector2.ZERO, extent)).end.x - extent.x
	var boards: Vector4 = Cubby.boards(style, hole, false)
	var inset: Vector4 = RoomKit.ROOM.rack_inset
	var lean: float = (boards.x - boards.z + reach - past) / 2.0
	var middle: float = (inset.x + inset.z) / 2.0
	if not is_equal_approx(style.content_margin_left, middle + lean):
		style.content_margin_left = middle + lean
		style.content_margin_right = middle - lean
