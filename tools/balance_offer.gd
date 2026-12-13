class_name BalanceOffer
extends RefCounted
## An item a counter offers that the player can buy now, with its price.

enum Kind {
	CADRE,
	REFORM,
	ENVELOPE,
	CAMPAIGN,
	PARCEL,
	PLOT_CARD,
	UPGRADE,
	DIRECTIVE,
	DECK_CARD,
	MARK,
}

var kind: Kind
## Slot on its shelf; unused for an upgrade.
var slot: int
var price: int
## True if the offer is at the black market.
var market: bool
## ID of the Cadre or Directive, the upgrade's kind, or the enhancement a desk gives. Empty
## for other kinds and for the desk that stamps.
var item_id: String
## ID of the deck card that a new deck card replaces, or that a desk marks;
## RunController.NO_CARD for other kinds.
var card: int = RunController.NO_CARD


func _init(
	offer_kind: Kind, offer_slot: int, offer_price: int, at_market: bool, id: String = ""
) -> void:
	kind = offer_kind
	slot = offer_slot
	price = offer_price
	market = at_market
	item_id = id


## Returns the dearest offer of kind `wanted` costing at most `budget` (the first on the
## shelf on a tie), or null.
static func dearest(offers: Array[BalanceOffer], wanted: Kind, budget: int) -> BalanceOffer:
	return _best(
		offers.filter(func(offer: BalanceOffer) -> bool: return offer.kind == wanted), budget, true
	)


## Returns the dearest offer of any kind costing at most `budget` (the first on a tie), or
## null.
static func dearest_of_any(offers: Array[BalanceOffer], budget: int) -> BalanceOffer:
	return _best(offers, budget, true)


## Returns the cheapest offer of kind `wanted` costing at most `budget` (the first on the
## shelf on a tie), or null.
static func cheapest(offers: Array[BalanceOffer], wanted: Kind, budget: int) -> BalanceOffer:
	return _best(
		offers.filter(func(offer: BalanceOffer) -> bool: return offer.kind == wanted), budget, false
	)


## Returns the dearest offer (or the cheapest if not `dearer`) costing at most `budget`.
static func _best(offers: Array, budget: int, dearer: bool) -> BalanceOffer:
	var best: BalanceOffer = null
	for offer: BalanceOffer in offers:
		if offer.price > budget:
			continue
		if best == null or (offer.price > best.price if dearer else offer.price < best.price):
			best = offer
	return best
