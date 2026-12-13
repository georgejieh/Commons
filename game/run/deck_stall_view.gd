class_name DeckStallView
extends RefCounted
## Read-only view of the state store's stall of cards for the communal deck: whether it
## sells this visit, each offer's card and price, and why an offer cannot be bought or cannot
## replace a deck card. A purchase goes through RunController.exchange_card.

## Why an offer cannot be bought, before any deck card is chosen to replace.
enum Why { NONE, SOLD, POOR, AT_MOST }

var _stall: DeckStall


func _init(stall: DeckStall) -> void:
	_stall = stall


## True when the stall sells this visit.
func is_open() -> bool:
	return _stall.is_open


## Returns the number of offers, sold ones included.
func count() -> int:
	return _stall.offers.count()


## Returns the maximum number of cards of one rank the deck may hold.
func most() -> int:
	return _stall.most()


## Returns the offer in `slot` as the card it would add to the deck, with its enhancement,
## or null once sold. It is a display stand-in with a negative id.
func card(slot: int) -> CardInstance:
	if _stall.offers.rank(slot) == CardOffers.SOLD:
		return null
	var shown: CardInstance = CardInstance.new(
		-1 - slot, _stall.offers.rank(slot), _stall.offers.suit(slot), CardInstance.Origin.DECK
	)
	if _stall.offers.enhancement(slot) != CardInstance.NO_ID:
		CardModifiers.enhance(shown, _stall.offers.enhancement(slot))
	return shown


## Returns the price in coupons of the offer in `slot`.
func price(slot: int) -> int:
	return _stall.offers.price(slot)


## Returns why the offer in `slot` cannot be bought, or NONE when it can.
func why(slot: int) -> Why:
	match _stall.check(slot):
		RunShop.Reason.OK:
			return Why.NONE
		RunShop.Reason.TOO_POOR:
			return Why.POOR
		RunShop.Reason.AT_MOST:
			return Why.AT_MOST
	return Why.SOLD


## Returns the string key giving why the offer in `slot` cannot replace the deck card in
## `out`, or "" when it can.
func refusal(slot: int, out: int) -> String:
	match _stall.check_exchange(slot, out):
		RunShop.Reason.OK:
			return ""
		RunShop.Reason.JOKER:
			return "exchange.refused.joker"
		RunShop.Reason.TOO_POOR:
			return "deck.refused.poor"
		RunShop.Reason.AT_MOST:
			return "exchange.refused.at_most"
	return "exchange.refused.other"
