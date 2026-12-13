class_name DeckExchange
extends RefCounted
## Rules for exchanging a communal deck card: one in, one out, so the deck always holds 54.
## The new card takes the leaving card's slot for the rest of the run, and the leaving
## card's marks go with it. No joker is offered or can leave. A rank may not exceed the
## data's most copies, but a rank may be emptied.


## Returns why a card of `rank` cannot come into the deck now, or OK.
static func check_in(state: RunState, run: RunParams, rank: int) -> RunShop.Reason:
	if state.deck.rank_counts()[rank] >= run.deck_rank_most:
		return RunShop.Reason.AT_MOST
	return RunShop.Reason.OK


## Returns why the card in `slot` cannot leave the deck, or OK.
static func check_out(state: RunState, slot: int) -> RunShop.Reason:
	if slot < 0 or slot >= Deck.SIZE:
		return RunShop.Reason.NO_SUCH_CARD
	if state.deck.rank_of(slot) >= Ranks.SMALL_JOKER:
		return RunShop.Reason.JOKER
	return RunShop.Reason.OK


## Returns the ranks in `offered` that the deck has room for, in order.
static func open_ranks(state: RunState, run: RunParams, offered: Array[int]) -> Array[int]:
	var counts: PackedByteArray = state.deck.rank_counts()
	var with_room: Array[int] = []
	for rank: int in offered:
		if rank < Ranks.SMALL_JOKER and counts[rank] < run.deck_rank_most:
			with_room.append(rank)
	return with_room


## Puts the card of `rank` and `suit`, with its enhancement or none, in `slot` for the rest
## of the run. The caller has checked both sides.
static func apply(state: RunState, slot: int, rank: int, suit: int, enhancement: String) -> void:
	state.deck.replace(slot, rank, suit)
	state.card_marks.stamps.erase(slot)
	state.card_marks.enhancements.erase(slot)
	if enhancement != CardInstance.NO_ID:
		state.card_marks.enhancements[slot] = enhancement
