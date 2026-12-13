class_name EnvelopeCounter
extends RefCounted
## One counter's envelopes: the offer, buying and opening one, and picking its item. The
## offer is drawn last on the shop stream. An envelope's contents are drawn on their own
## stream when it is bought, so they replay from the saved commands and shift no shop draw.
## While an envelope is open the player must pick one item or none.

## The stock marker for a slot whose envelope is already bought.
const SOLD: String = ""
## The pick that keeps nothing.
const NOTHING: int = -1

## The Campaign counter whose sold-back Campaigns an envelope may not offer again this visit.
var sold_back: CampaignCounter = null

var _state: RunState
var _params: ShopParams
var _run: RunParams
var _directives: Array[DirectiveDef]
var _campaigns: Array[CampaignDef]
var _stock: Array[String] = []
## The envelope ID bought this visit, or empty.
var _bought: String = ""
## The open envelope and its items; null and empty when none is open.
var _opened: EnvelopeDef = null
var _items: Array[EnvelopeItem] = []


func _init(
	state: RunState,
	params: ShopParams,
	directives: Array[DirectiveDef],
	campaigns: Array[CampaignDef],
	run: RunParams
) -> void:
	_state = state
	_params = params
	_directives = directives
	_campaigns = campaigns
	_run = run


## Replaces the stock with these envelope IDs. For tests and tools; the run never calls it.
func stock_with(ids: Array[String]) -> void:
	_stock.assign(ids)


## Envelope IDs per slot; SOLD marks one already bought.
func stock() -> Array[String]:
	return _stock.duplicate()


## Cost of the envelope in `slot`, including the run's price raises.
func price(slot: int) -> int:
	return RunShop.price_of(_state, _params, definition(_stock[slot]).cost)


## Number of items the envelope shows: its own count plus any Reform bonus.
func choices(envelope_id: String) -> int:
	return definition(envelope_id).choices + RunReforms.extra_envelope_choices(_state)


## True when a reroll could offer another kind.
func reroll_changes() -> bool:
	return _bought.is_empty() and _params.envelope_offers > 0 and _open_kinds().size() > 1


## Returns why the slot cannot be bought, or OK: no such slot, sold out or empty, or
## too poor.
func check(slot: int) -> RunShop.Reason:
	if slot < 0 or slot >= _stock.size():
		return RunShop.Reason.NO_SUCH_SLOT
	if _stock[slot] == SOLD or not _shows_anything(definition(_stock[slot])):
		return RunShop.Reason.SOLD_OUT
	if _state.coupons < price(slot):
		return RunShop.Reason.TOO_POOR
	return RunShop.Reason.OK


## Buys the envelope in `slot` and opens it, drawing its contents.
func buy(slot: int) -> RunShop.Reason:
	var reason: RunShop.Reason = check(slot)
	if reason != RunShop.Reason.OK:
		return reason
	_state.coupons -= price(slot)
	_opened = definition(_stock[slot])
	var stream: RandomStream = RandomStream.new(RandomStreams.derive_seed(_state.run_seed, _key()))
	_items = EnvelopeContents.draw(
		_opened, choices(_opened.id), _state, _run, _directives, _campaigns, stream
	)
	_stock[slot] = SOLD
	_bought = _opened.id
	return RunShop.Reason.OK


## The envelope bought this visit, or empty.
func bought_id() -> String:
	return _bought


## True while an envelope is open and a pick is owed.
func is_open() -> bool:
	return _opened != null


## The open envelope's ID, or empty.
func opened_id() -> String:
	return "" if _opened == null else _opened.id


## Copies of what the open envelope shows, in order.
func items() -> Array[EnvelopeItem]:
	var copies: Array[EnvelopeItem] = []
	for item: EnvelopeItem in _items:
		copies.append(item.copy())
	return copies


## Returns why the item at `index` cannot be kept, or OK. NOTHING can always be picked.
## A deck card is also checked against the deck card `out` it would replace.
func check_pick(index: int, out: int = Deck.NO_SLOT) -> RunShop.Reason:
	if _opened == null:
		return RunShop.Reason.NO_ENVELOPE
	if index == NOTHING:
		return RunShop.Reason.OK
	if index < 0 or index >= _items.size():
		return RunShop.Reason.NO_SUCH_SLOT
	var item: EnvelopeItem = _items[index]
	if item.content == EnvelopeDef.Content.CAMPAIGN and sold_back != null:
		if sold_back.withheld.has(item.item_id):
			return RunShop.Reason.SOLD_BACK
	return EnvelopeContents.check(item, _state, _run, out)


## Keeps the item at `index` for `seat`, or nothing, and closes the envelope. A deck card
## replaces the deck card `out`; without one it is refused and the envelope stays open.
func pick(index: int, seat: int, out: int = Deck.NO_SLOT) -> RunShop.Reason:
	var reason: RunShop.Reason = check_pick(index, out)
	if reason != RunShop.Reason.OK:
		return reason
	if index != NOTHING:
		reason = EnvelopeContents.take(_items[index], _state, _run, seat, _directives, out)
		if reason != RunShop.Reason.OK:
			return reason
	_opened = null
	_items.clear()
	return RunShop.Reason.OK


## A new visit: nothing offered, bought or open.
func clear() -> void:
	_stock.clear()
	_bought = ""
	_opened = null
	_items.clear()


## Draws the visit's offer on the shop stream; a reroll calls it again. Does nothing once
## an envelope was bought. With a single kind available no draw is made.
func draw() -> void:
	if not _bought.is_empty():
		return
	_stock.clear()
	var open: Array[EnvelopeDef] = _open_kinds()
	var stream: RandomStream = _state.streams.stream(RandomStreams.SHOP)
	while _stock.size() < _params.envelope_offers and not open.is_empty():
		var index: int = 0
		if open.size() > 1:
			index = stream.next_int(0, open.size() - 1)
		_stock.append(open[index].id)
		open.remove_at(index)


## The envelope kind with this ID, or null when the counter sells none.
func definition(envelope_id: String) -> EnvelopeDef:
	for envelope: EnvelopeDef in _params.envelopes:
		if envelope.id == envelope_id:
			return envelope
	return null


## The kinds this counter sells that have something to show, in data order.
func _open_kinds() -> Array[EnvelopeDef]:
	return _params.envelopes.filter(_shows_anything)


func _shows_anything(envelope: EnvelopeDef) -> bool:
	return (
		envelope != null
		and EnvelopeContents.has_any(envelope, _state, _run, _directives, _campaigns)
	)


## Seed key for the open envelope's contents: the visit is the Set just finished.
func _key() -> String:
	var visit: int = _state.set_number()
	return "envelope:%d:%s" % [visit, _opened.id]
