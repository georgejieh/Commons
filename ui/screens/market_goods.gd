class_name MarketGoods
extends RefCounted
## Goods only the black market sells: private-plot cards on a clipboard beside the Cadres, and
## plot upgrades on the back shelf. Each purchase is checked against the tutorial's gate by
## action name and slot, plays its sound and is reported through `spent`.

## Emitted when a card or an upgrade was bought.
signal spent
## Emitted when the upgrade tickets were rebuilt, so the shelf can refit them.
signal shown

## Prop shown for each upgrade kind: a rack for a larger plot, an open box for an extra swap.
const THINGS: Dictionary[String, String] = {
	"capacity": RoomParts.RACK,
	"swaps": RoomParts.BOX_OPEN,
}
## Gap between a plot card and its ticket, in pixels.
const ITEM_GAP: int = 8
## Gap between the plot's cards, in pixels; keeps neighbouring tickets at least 12 px apart.
const CARD_GAP: int = 32

## Column holding the plot cards, on the clipboard.
var sheet: VBoxContainer = VBoxContainer.new()
## Upgrade tickets, for the back shelf.
var upgrades: HBoxContainer = HBoxContainer.new()

var _board: PanelContainer = RoomKit.clipboard()
var _shop: StallContext
var _items: Array[BuyItem] = []


## Binds the shared stall context `shop`; call once, before the first refresh.
func setup(shop: StallContext) -> void:
	_shop = shop
	sheet.add_theme_constant_override("separation", 10)
	upgrades.add_theme_constant_override("separation", 0)
	upgrades.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board.add_child(sheet)


## The clipboard that holds the sheet.
func panel() -> Control:
	return _board


## Rebuilds the upgrade tickets and plot cards from the desk.
func refresh() -> void:
	_show_upgrades()
	_show_stall()


## The card view in stall `slot`, or null, for tests.
func card_view(slot: int) -> CardView:
	return _items[slot].view if slot < _items.size() else null


## The Buy button under the plot card in `slot`, or null.
func card_button(slot: int) -> Button:
	return _items[slot].buy if slot < _items.size() else null


## Builds one ticket per upgrade, disabled when sold out or unaffordable.
func _show_upgrades() -> void:
	ScreenKit.clear(upgrades)
	var desk: ShopDesk = _shop.desk
	for kind: String in desk.upgrade_kinds():
		var text: String = tr("market.upgrade." + kind).format({"price": desk.upgrade_price(kind)})
		if desk.upgrades_left(kind) <= 0:
			text = tr("market.upgrade.%s.out" % kind)
		var prop_name: String = THINGS.get(kind, "")
		var ticket: PropButton = PropButton.new(prop_name, prop_name)
		ticket.theme_type_variation = CommonsTheme.COUPON
		ticket.text = text
		ticket.disabled = not desk.can_upgrade(kind)
		ticket.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_shop.slip.follow(ticket, "", tr("market.upgrade.%s.tip" % kind))
		ticket.pressed.connect(_buy.bind(_shop.controller.upgrade.bind(kind), "upgrade"))
		upgrades.add_child(ticket)
	shown.emit()


## Builds each plot card on offer above its Buy button.
func _show_stall() -> void:
	ScreenKit.clear(sheet)
	_items.clear()
	var desk: ShopDesk = _shop.desk
	var head: Label = ScreenKit.eyebrow(
		tr("market.plot").format({"held": desk.plot_size(), "room": desk.plot_capacity()})
	)
	sheet.add_child(head)
	var cards: HBoxContainer = HBoxContainer.new()
	cards.add_theme_constant_override("separation", CARD_GAP)
	# Added to the tree first: a card view can show a card only once it is in the tree.
	sheet.add_child(cards)
	var rule: String = tr("market.plot.tip")
	for slot: int in desk.plot_card_count():
		var card: CardInstance = desk.plot_card(slot)
		var item: BuyItem = BuyItem.new(cards, card, 1.0, ITEM_GAP)
		if card != null:
			var affordable: bool = desk.can_buy_plot_card(slot)
			BuyTicket.dress(
				item.buy, affordable, desk.plot_card_price(slot), _shop.controller.run.coupons()
			)
		var title: String = "" if card == null else ExchangeChoice.card_text(card)
		_shop.slip.follow(item.buy, title, rule)
		var act: Callable = _shop.controller.plot_card.bind(slot)
		item.buy.pressed.connect(_buy.bind(act, "plot_card", slot))
		_items.append(item)


# Runs `act` unless an animation is playing or the tutorial gate refuses `action`.
func _buy(act: Callable, action: String, slot: int = -1) -> void:
	if _shop.busy.call() or not _shop.app.arrival.attempt(action, slot):
		return
	act.call()
	Audio.play(AudioEvents.STORE_BUY)
	spent.emit()
