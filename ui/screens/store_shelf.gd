class_name StoreShelf
extends Control
## A shop's back shelf: a cubbyhole for each of the page's controls (reroll bell, the state
## store's curtain, deck box, desk or black market upgrades), and the door. The row is as
## wide as the wall; props and then labels shrink to fit, never below the standard text
## size. The door is first in the tree to keep its focus order but lies outside the row.

## Emitted with the height the cubbyholes could use: the tallest props the row's width allows.
signal wants(tall: float)

## Rerolls the Cadres on the counter, at the price it shows.
var reroll: PropButton = PropButton.new(
	RoomParts.BELL, RoomParts.BELL_PRESSED, PropButton.Opens.ON_PRESS
)
## The door: the way on, or in the black market the way back. The page's first button.
var door: RoomDoor
## The state store's way to the black market; null in the black market.
var curtain: PropButton = null
## Opens the deck sheet, read-only.
var deck: PropButton = PropButton.new(RoomParts.BOX, RoomParts.BOX_OPEN)
## The cubbyholes, in order.
var row: HBoxContainer = HBoxContainer.new()


## Builds the shelf for the black market (`market` true) or the state store.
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


## Adds the state store's desk and its deck cards in the last cubbyholes.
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


## Adds the black market's upgrades between the bell and the card box.
func add_upgrades(goods: MarketGoods) -> void:
	row.add_child(goods.upgrades)
	row.move_child(goods.upgrades, reroll.get_index() + 1)
	goods.shown.connect(fit)


## Sizes props to the cubbyhole height and words to the chosen text size, then shrinks what
## is too wide for the wall: props first, then labels, then the deck cards' price tags,
## never below the standard size. Spare width is shared by what each piece needs.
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
	# A fit run during the row's sort loses its own sort, so sort again afterwards;
	# otherwise the bell can overlap the curtain.
	row.queue_sort.call_deferred()


## Sets the props as tall as the cubbyholes, or as tall as the row's width allows with every
## word at its size.
func _fit_things(props: Array[Control]) -> void:
	var room: StoreRoom = RoomKit.ROOM
	var boards: float = room.cubby_inset.y + room.cubby_inset.w
	var shapes: float = 0.0
	for prop: PropButton in props:
		prop.set_thing_tall(room.prop_height.y)
		shapes += prop.thing_shape()
	var overflow: float = maxf(row.get_combined_minimum_size().x - size.x, 0.0)
	var max_height: float = floorf(room.prop_height.y - overflow / maxf(shapes, 1.0))
	max_height = maxf(max_height, room.prop_height.x)
	wants.emit(max_height + boards)
	var thing_height: float = clampf(size.y - boards, room.prop_height.x, max_height)
	# Pieces round up their minimum width, so the row can still be a pixel too wide; shrink the
	# props further rather than the words.
	while true:
		for prop: PropButton in props:
			prop.set_thing_tall(thing_height)
		if _stands() or thing_height <= room.prop_height.x:
			return
		thing_height = maxf(thing_height - 1.0, room.prop_height.x)


## Divides a row's spare width among its pieces in proportion to their minimum widths.
static func _share(holder: HBoxContainer) -> void:
	for child: Node in holder.get_children():
		var piece: Control = child as Control
		piece.size_flags_stretch_ratio = maxf(piece.get_combined_minimum_size().x, 1.0)
		if piece is HBoxContainer:
			_share(piece as HBoxContainer)


## True when the row fits within the wall's width.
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


## Centres the deck cards and tags as one group between the cubbyhole's posts, by their
## painted extent rather than their boxes: the first rack paints past its card on the left
## and the last tag's paint ends inside its box on the right. The margins are set so the
## painted gaps to both posts match.
func _centre_cards(hole: PanelContainer, cards: HBoxContainer) -> void:
	var items: Array[Node] = cards.get_children()
	if items.is_empty():
		return
	var first: Control = items[0]
	var last: Control = items[items.size() - 1]
	var rack: CardRack = first.get_child(0) as CardRack
	var tag: Button = last.get_child(last.get_child_count() - 1) as Button
	var hole_style: RoomBox = hole.get_theme_stylebox("panel") as RoomBox
	if rack == null or tag == null or hole_style == null:
		return
	var tag_style: RoomBox = tag.get_theme_stylebox("normal") as RoomBox
	if tag_style == null:
		return
	var reach: float = -rack.painted().position.x
	var extent: Vector2 = tag.get_combined_minimum_size()
	var past: float = tag_style.painted_rect(Rect2(Vector2.ZERO, extent)).end.x - extent.x
	var boards: Vector4 = Cubby.boards(hole_style, hole, false)
	var inset: Vector4 = RoomKit.ROOM.rack_inset
	var lean: float = (boards.x - boards.z + reach - past) / 2.0
	var middle: float = (inset.x + inset.z) / 2.0
	if not is_equal_approx(hole_style.content_margin_left, middle + lean):
		hole_style.content_margin_left = middle + lean
		hole_style.content_margin_right = middle - lean
