class_name EnvelopeShelf
extends RefCounted
## Read-only view of a shop's envelope: what is offered, its price and whether it can be
## bought, then once open, its items and whether each can be kept. Buying and keeping go
## through the run controller.

## Item kind: a Directive.
const KIND_DIRECTIVE: int = EnvelopeDef.Content.DIRECTIVE
## Item kind: a Campaign.
const KIND_CAMPAIGN: int = EnvelopeDef.Content.CAMPAIGN
## Item kind: a stamped card for the plot.
const KIND_STAMPED: int = EnvelopeDef.Content.STAMPED_CARD
## Item kind: a model card for the plot.
const KIND_MODEL: int = EnvelopeDef.Content.MODEL_CARD
## Item kind: a card for the communal deck.
const KIND_DECK: int = EnvelopeDef.Content.DECK_CARD
## Item kind: a marked card for the communal deck.
const KIND_MARKED_DECK: int = EnvelopeDef.Content.MARKED_DECK_CARD

## True for the black market's counter.
var market: bool = false

var _counter: EnvelopeCounter
var _seat: int


func _init(counter: EnvelopeCounter, seat: int, from_market: bool) -> void:
	_counter = counter
	_seat = seat
	market = from_market


## Returns the envelope id in each slot; empty for one already bought.
func stock() -> Array[String]:
	return _counter.stock()


## Returns the price in coupons of the envelope in `slot`.
func price(slot: int) -> int:
	return _counter.price(slot)


## True when the envelope in `slot` can be bought now.
func can_buy(slot: int) -> bool:
	return _counter.check(slot) == RunShop.Reason.OK


## Returns the envelope's display name.
func envelope_name(envelope_id: String) -> String:
	return tr(_counter.definition(envelope_id).name_key)


## Returns the envelope's rules text, with its number of choices filled in.
func envelope_text(envelope_id: String) -> String:
	var text: String = tr(_counter.definition(envelope_id).text_key)
	return text.format({"choices": _counter.choices(envelope_id)})


## Returns the wrapping style the screen draws the envelope with.
func wrapping(envelope_id: String) -> EnvelopeDef.Wrapping:
	return _counter.definition(envelope_id).wrapping


## Returns the id of the envelope bought this visit, or empty if none.
func bought_id() -> String:
	return _counter.bought_id()


## True once the bought envelope has been opened.
func is_open() -> bool:
	return _counter.is_open()


## Returns the open envelope's id, or empty.
func opened_id() -> String:
	return _counter.opened_id()


## Returns the number of items in the open envelope.
func count() -> int:
	return _counter.items().size()


## Returns the kind of item `index` in the open envelope, one of the KIND_ constants.
func kind(index: int) -> int:
	return _counter.items()[index].content


## Returns the id of item `index` in the open envelope; a card has none.
func item_id(index: int) -> String:
	return _counter.items()[index].item_id


## Returns item `index` as the card it would add to the plot or deck, with its mark, or
## null for a non-card. It is a display stand-in with a negative id; the real id is assigned
## when the card is kept.
func card(index: int) -> CardInstance:
	var item: EnvelopeItem = _counter.items()[index]
	if item.is_deck_card():
		var dealt: CardInstance = CardInstance.new(
			-1 - index, item.rank, item.suit, CardInstance.Origin.DECK
		)
		if item.enhancement != CardInstance.NO_ID:
			CardModifiers.enhance(dealt, item.enhancement)
		return dealt
	if not item.is_plot_card():
		return null
	var shown: CardInstance = CardInstance.new(
		-1 - index, item.rank, item.suit, CardInstance.Origin.PLOT
	)
	if item.content == EnvelopeDef.Content.STAMPED_CARD:
		CardModifiers.stamp(shown, _seat)
	else:
		CardModifiers.enhance(shown, CardInstance.MODEL)
	return shown


## True when item `index` is a card for the communal deck, kept by naming the deck card it
## replaces.
func is_deck_card(index: int) -> bool:
	return _counter.items()[index].is_deck_card()


## Returns the string key giving why item `index` cannot replace the deck card `out`, or
## "" when it can.
func exchange_refusal(index: int, out: int) -> String:
	match _counter.check_pick(index, out):
		RunShop.Reason.OK:
			return ""
		RunShop.Reason.JOKER:
			return "exchange.refused.joker"
		RunShop.Reason.AT_MOST:
			return "exchange.refused.at_most"
	return "exchange.refused.other"


## True when item `index` can be kept now.
func can_take(index: int) -> bool:
	return _counter.check_pick(index) == RunShop.Reason.OK


## Returns the string key giving why item `index` cannot be kept, or empty when it can.
func refusal_key(index: int) -> String:
	match _counter.check_pick(index):
		RunShop.Reason.OK:
			return ""
		RunShop.Reason.CAMPAIGNS_FULL:
			return "envelope.refused.campaigns_full"
		RunShop.Reason.PLOT_FULL:
			return "envelope.refused.plot_full"
		RunShop.Reason.SOLD_BACK:
			return "envelope.refused.sold_back"
		RunShop.Reason.AT_MOST:
			return "exchange.refused.at_most"
	return "envelope.refused.other"
