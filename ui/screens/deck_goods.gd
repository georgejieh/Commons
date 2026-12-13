class_name DeckGoods
extends RefCounted
## The state store's stall of cards for the communal deck, counterpart of the black market's
## plot stall (MarketGoods). Pressing a card's tag opens the deck sheet on an ExchangeChoice;
## the exchange goes through the run controller.

## Scale of the cards: no taller than a cubbyhole, with the rank printed at 16 px, the least
## type size a page may use.
const CARD_SCALE: float = 0.4
## Gap between a card and its price tag, in pixels.
const GAP: int = 18

## Gap between one offer and the next, in pixels.
const BETWEEN: int = 12

## The offers, for their cubbyhole.
var strip: HBoxContainer = HBoxContainer.new()

var _shop: StallContext
var _items: Array[BuyItem] = []


## Sets the shop whose stall to show.
func setup(shop: StallContext) -> void:
	_shop = shop
	strip.add_theme_constant_override("separation", BETWEEN)


## Returns the Buy ticket under an offer, or null, for tests and the playtest.
func card_button(slot: int) -> Button:
	return _items[slot].buy if slot < _items.size() else null


## Returns the card shown in an offer's place, for tests.
func card_view(slot: int) -> CardView:
	return _items[slot].view if slot < _items.size() else null


## Rebuilds the offers from the stall; during the arrival there is no stall.
func refresh() -> void:
	ScreenKit.clear(strip)
	_items.clear()
	var stall: DeckStallView = _shop.controller.store.deck_stall()
	strip.visible = stall.is_open()
	if not stall.is_open():
		return
	var coupons: int = _shop.controller.run.coupons()
	for slot: int in stall.count():
		_offer(stall, slot, coupons)


func _offer(stall: DeckStallView, slot: int, coupons: int) -> void:
	var card: CardInstance = stall.card(slot)
	var item: BuyItem = BuyItem.new(strip, card, CARD_SCALE, GAP)
	if card != null:
		var why: DeckStallView.Why = stall.why(slot)
		var ticket_reason: BuyTicket.Why = BuyTicket.Why.FULL
		if why == DeckStallView.Why.AT_MOST:
			ticket_reason = BuyTicket.Why.AT_MOST
		BuyTicket.dress(
			item.buy, why == DeckStallView.Why.NONE, stall.price(slot), coupons, ticket_reason
		)
	item.buy.pressed.connect(_choose.bind(slot))
	var rule: String = tr("store.deck.tip").format({"most": stall.most()})
	var title: String = "" if card == null else ExchangeChoice.card_text(card)
	_shop.slip.follow(item.buy, title, rule)
	_items.append(item)


## Opens the deck sheet to pick the card that offer `slot` replaces.
func _choose(slot: int) -> void:
	if _shop.busy.call():
		return
	var stall: DeckStallView = _shop.controller.store.deck_stall()
	var card: CardInstance = stall.card(slot)
	if card == null:
		return
	_shop.slip.hide_slip()
	var confirm: String = tr("exchange.confirm").format({"price": stall.price(slot)})
	var refuse: Callable = func(out_card_id: int) -> String: return stall.refusal(slot, out_card_id)
	var act: Callable = func(out_card_id: int) -> int:
		return _shop.controller.exchange_card(slot, out_card_id)
	_shop.deck.open_choice(ExchangeChoice.new(card, confirm, refuse, act))
