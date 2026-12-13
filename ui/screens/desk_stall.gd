class_name DeskStall
extends RefCounted
## A shop's desk: an ink pad with a seal, labelled with the mark the desk gives this visit (the
## state store's enhancement or the black market's stamp) and its price, with the desk's rule in
## the shared slip beside it. Pressing it opens the deck sheet to choose a card. Once a card is
## marked it says so until the next visit, and it is disabled while coupons are short. During
## the arrival there is no desk.

## The desk's ink pad, labelled with the mark and its price; pressing it opens the deck sheet.
## It sits in a cubbyhole in the state store and on the shelf in the black market.
var ticket: PropButton

var _desk: DeskView
var _market: bool = false
var _sheet: DeckSheet
var _slip: DetailSlip
var _screen_busy: Callable


func _init(market: bool) -> void:
	ticket = PropButton.new(
		RoomParts.PAD, RoomParts.PAD_LIFTED, PropButton.Opens.ON_HOVER, not market
	)
	ticket.theme_type_variation = CommonsTheme.COUPON


## Connects the ticket to `shop`'s desk, deck sheet and slip, and makes the slip follow it.
func setup(shop: StallContext) -> void:
	_desk = shop.controller.store.mark_desk(shop.market)
	_market = shop.market
	_sheet = shop.deck
	_slip = shop.slip
	_screen_busy = shop.busy
	ticket.pressed.connect(_choose)
	var stamps: bool = _desk.stamps()
	var title: String = tr("desk.stamp") if stamps else _mark()
	var rule: String = tr("desk.rule.stamp" if stamps else "desk.rule.mark")
	_slip.follow(ticket, title, rule.format({"mark": _mark()}))


## Shows the ticket as the desk stands: offered, used this visit, or gone.
func show_offer() -> void:
	ticket.visible = _desk.is_open()
	if not ticket.visible:
		return
	var values: Dictionary[String, Variant] = {"mark": _mark(), "price": _desk.price()}
	var key: String = "desk.ticket.stamp" if _desk.stamps() else "desk.ticket"
	if _desk.used():
		key = "desk.used.stamp" if _desk.stamps() else "desk.used"
	ticket.text = tr(key).format(values)
	ticket.disabled = not _desk.affordable()


func _mark() -> String:
	return DeckSheet.mark_name(_desk.offer())


func _choose() -> void:
	if _screen_busy.call():
		return
	_slip.hide_slip()
	_sheet.open_choice(DeskChoice.new(_desk, _market))
