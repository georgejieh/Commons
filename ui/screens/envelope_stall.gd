class_name EnvelopeStall
extends RefCounted
## A shop's envelope offer on the counter and, once bought, the EnvelopeOverlay that opens
## it. The screen takes no purchases while the overlay is open. An envelope still open when
## the page opens, such as after a load, is shown open at once.

## Emitted when coupons were spent, so the screen can update the count.
signal spent
## Emitted when the envelope was answered and the overlay is gone.
signal settled

## The offers, one CounterPanel each.
var offers: HBoxContainer = HBoxContainer.new()

var _app: App
var _market: bool = false
var _shelf: EnvelopeShelf
var _slip: DetailSlip
var _screen_busy: Callable
var _host: Control
var _deck: DeckSheet
var _overlay: EnvelopeOverlay = null


## Binds the stall to `shop`; a bought envelope opens over `host`.
func setup(shop: StallContext, host: Control) -> void:
	_app = shop.app
	_market = shop.market
	_shelf = shop.controller.store.envelope_shelf(shop.market)
	_slip = shop.slip
	_screen_busy = shop.busy
	_host = host
	_deck = shop.deck
	offers.add_theme_constant_override("separation", 12)


## True while an envelope is open over the page.
func is_busy() -> bool:
	return _overlay != null and is_instance_valid(_overlay)


## The open envelope's overlay, or null while none is open, for tests.
func overlay() -> EnvelopeOverlay:
	return _overlay if is_busy() else null


## Rebuilds the offers from the shelf's current stock.
func show_offer() -> void:
	ScreenKit.clear(offers)
	var stock: Array[String] = _shelf.stock()
	for slot: int in stock.size():
		offers.add_child(_offer(slot, stock[slot]))


## The offer's panel in `slot`, or null.
func panel(slot: int) -> CounterPanel:
	if slot < 0 or slot >= offers.get_child_count():
		return null
	return offers.get_child(slot) as CounterPanel


## Shows an envelope that is already open, such as after a load, without animation.
func resume() -> void:
	var opened: EnvelopeShelf = _app.controller.store.opened_envelope()
	if opened != null and not is_busy():
		_open(opened, Rect2(), false)


func _offer(slot: int, envelope_id: String) -> CounterPanel:
	var counter_panel: CounterPanel = CounterPanel.new()
	if envelope_id.is_empty():
		if not _shelf.bought_id().is_empty():
			counter_panel.set_wrapping(_shelf.wrapping(_shelf.bought_id()))
		counter_panel.sold(CounterPanel.Look.ENVELOPE, tr("envelope.opened"))
		return counter_panel
	counter_panel.set_wrapping(_shelf.wrapping(envelope_id))
	counter_panel.offer(
		CounterPanel.Look.ENVELOPE,
		tr("envelope.eyebrow"),
		envelope_id,
		_shelf.envelope_name(envelope_id),
		_shelf.envelope_text(envelope_id),
		tr("store.buy").format({"price": _shelf.price(slot)})
	)
	var coupons: int = _app.controller.run.coupons()
	var affordable: bool = _shelf.can_buy(slot)
	BuyTicket.dress(counter_panel.buy, affordable, _shelf.price(slot), coupons, BuyTicket.Why.EMPTY)
	counter_panel.buy.pressed.connect(_buy.bind(slot, counter_panel))
	counter_panel.described.connect(_describe)
	counter_panel.left.connect(_slip.hide_for)
	return counter_panel


func _describe(described: CounterPanel) -> void:
	_slip.show_for(described, described.title, described.rule)


## Buys the envelope and opens it over the page, starting from the offer's rect.
func _buy(slot: int, offered: CounterPanel) -> void:
	if is_busy() or _screen_busy.call():
		return
	var offer_rect: Rect2 = offered.get_global_rect()
	if _app.controller.envelope_buy(slot, _market) != RunController.OK:
		show_offer()
		return
	Audio.play(AudioEvents.STORE_BUY)
	spent.emit()
	_slip.hide_slip()
	show_offer()
	_open(_shelf, offer_rect, true)


func _open(shelf: EnvelopeShelf, offer_rect: Rect2, animate: bool) -> void:
	_overlay = EnvelopeOverlay.new()
	_host.add_child(_overlay)
	_overlay.closed.connect(_on_closed)
	_overlay.open(_app.controller, shelf, offer_rect, animate, _deck)


func _on_closed() -> void:
	_overlay = null
	show_offer()
	settled.emit()
