class_name DeckOrder
extends RefCounted
## Unplanned Economy's deal: between rounds of a Quota the deck is gathered as the last
## round left it and cut, not shuffled. gather() takes played cards in play order, then each
## seat's unplayed cards, then the unplayed kitty, deck cards only; a deck card a swap took
## out of the round is added at the end in ID order, so every deck card appears exactly
## once. deal() cuts at a point drawn on the deal stream and deals in order.


## Returns the deck IDs a finished round leaves, in gathering order.
static func gather(round_state: RoundState) -> Array[int]:
	var kitty: Array[int] = []
	var order: Array[int] = []
	for event: RoundEvent in round_state.events():
		if event.type == RoundEvent.Type.KITTY_TAKEN:
			kitty.assign(event.card_ids)
		elif event.type == RoundEvent.Type.PLAYED:
			order.append_array(event.card_ids)
	for seat: int in Seats.COUNT:
		for card: CardInstance in round_state.view_for(seat).own_cards:
			if not kitty.has(card.id()):
				order.append(card.id())
	order.append_array(kitty)
	return whole(order)


## Returns the deck cards of `order`, each once in its first place, then any deck card it
## lacks in ID order.
static func whole(order: Array[int]) -> Array[int]:
	var seen: Dictionary[int, bool] = {}
	var kept: Array[int] = []
	for card_id: int in order:
		if card_id >= 0 and card_id < Deck.SIZE and not seen.has(card_id):
			seen[card_id] = true
			kept.append(card_id)
	for deck_id: int in Deck.SIZE:
		if not seen.has(deck_id):
			kept.append(deck_id)
	return kept


## Returns `order` with its first `at` cards moved to the end, as a cut does.
static func cut(order: Array[int], at: int) -> Array[int]:
	return order.slice(at) + order.slice(0, at)


## Deals the gathered order after one cut drawn on `stream`, with the saved marks applied.
static func deal(
	order: Array[int], deck: Deck, marks: CardMarks, stream: RandomStream
) -> DealResult:
	var cut_order: Array[int] = cut(order, stream.next_int(1, order.size() - 1))
	var cards: Array[CardInstance] = []
	for deck_id: int in cut_order:
		cards.append(deck.card(deck_id))
	marks.apply(cards)
	return Dealer.deal_in_order(cards)


## Returns true when a saved order is empty or holds every deck card exactly once.
static func is_valid(value: Variant) -> bool:
	if not value is Array:
		return false
	var order: Array = value
	if order.is_empty():
		return true
	if order.size() != Deck.SIZE:
		return false
	var seen: Dictionary[int, bool] = {}
	for entry: Variant in order:
		if not RunState.is_whole(entry):
			return false
		var card_id: int = int(entry)
		if card_id < 0 or card_id >= Deck.SIZE or seen.has(card_id):
			return false
		seen[card_id] = true
	return true
