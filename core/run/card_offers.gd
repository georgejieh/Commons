class_name CardOffers
extends RefCounted
## The cards a stall offers in one visit: a rank, a suit and perhaps an enhancement, priced
## by rank and mark under any raise the books made. The black market's plot stall and the
## state store's deck stall each use one, from their own CardStallParams. An offer draws
## rank, then suit, then (if the data marks some) the enhancement. Offers are never saved;
## a save in the shop replays the visit, which draws them again.

## Rank held in a slot once its card is bought.
const SOLD: int = Ranks.INVALID
## Divisor for drawing whether an offer is marked, against the data's marked_percent.
const PERCENT: int = 100

var _state: RunState
var _params: CardStallParams
# The rank, suit and enhancement offered in each slot; the rank is SOLD once bought.
var _ranks: Array[int] = []
var _suits: Array[int] = []
var _marks: Array[String] = []


func _init(state: RunState, params: CardStallParams) -> void:
	_state = state
	_params = params


## Draws a visit's offers on `stream`, each rank chosen from `open`.
func draw(stream: RandomStream, open: Array[int]) -> void:
	clear()
	if open.is_empty():
		return
	for offer: int in _params.offers:
		_ranks.append(open[stream.next_int(0, open.size() - 1)])
		var drawn_suit: int = stream.next_int(0, Deck.SUITS - 1)
		if not _params.suits.is_empty():
			drawn_suit = _params.suits[offer % _params.suits.size()]
		_suits.append(drawn_suit)
		var mark: String = CardInstance.NO_ID
		if _params.marked_percent > 0 and stream.next_int(0, PERCENT - 1) < _params.marked_percent:
			var kinds: Array[String] = CardInstance.ENHANCEMENTS
			mark = kinds[stream.next_int(0, kinds.size() - 1)]
		_marks.append(mark)


## Forgets every offer, as at the start of a draw or when the stall closes.
func clear() -> void:
	_ranks.clear()
	_suits.clear()
	_marks.clear()


## Returns the ranks the data offers, in its order.
func ranks() -> Array[int]:
	return _params.ranks


## Returns how many slots were drawn this visit, including bought ones.
func count() -> int:
	return _ranks.size()


## Returns the rank offered in `slot`, or SOLD.
func rank(slot: int) -> int:
	return _ranks[slot]


## Returns the suit offered in `slot`.
func suit(slot: int) -> int:
	return _suits[slot]


## Returns the enhancement the slot's card carries, or CardInstance.NO_ID.
func enhancement(slot: int) -> String:
	return _marks[slot]


## Returns true when `slot` is one of this visit's slots.
func has_slot(slot: int) -> bool:
	return slot >= 0 and slot < _ranks.size()


## Returns what the slot's card costs: its rank's price plus the mark's, with the books'
## raise.
func price(slot: int) -> int:
	var cost: int = _params.costs[_params.ranks.find(_ranks[slot])]
	if _marks[slot] != CardInstance.NO_ID:
		cost += _params.mark_cost
	return RunBooks.priced(_state, cost)


## Charges the slot's price in coupons and marks it sold.
func sell(slot: int) -> void:
	_state.coupons -= price(slot)
	_ranks[slot] = SOLD
