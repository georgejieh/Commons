class_name RunWild
extends RefCounted
## Draws the round's wild ranks on the deal stream (Mass Line after each deal, Model Worker
## when used). A rank from 3 to 2 is drawn, never one already wild or absent from the deck.
## Ranks stay in RunState.wild_ranks until the round ends and are wild for the player's seat
## only.

## The most ranks wild at once; saved wild ranks are validated against it.
const MAX_RANKS: int = ReadingCodec.MAX_WILD_RANKS


## True when another rank can be made wild this round.
static func has_room(state: RunState) -> bool:
	return state.wild_ranks.size() < MAX_RANKS


## Makes one more rank wild, drawn on `stream` from the ranks not yet wild, and returns it.
## The caller must check has_room() first.
static func add(state: RunState, stream: RandomStream) -> int:
	var open: Array[int] = []
	var counts: PackedByteArray = state.deck.rank_counts()
	for rank: int in Ranks.TWO + 1:
		if not state.wild_ranks.has(rank) and counts[rank] > 0:
			open.append(rank)
	var drawn: int = open[stream.next_int(0, open.size() - 1)]
	state.wild_ranks.append(drawn)
	return drawn


## Returns the event announcing that `rank` became wild, listing every wild rank.
static func event(state: RunState, rank: int) -> RunEvent:
	var parts: PackedStringArray = []
	for wild: int in state.wild_ranks:
		parts.append(str(wild))
	return RunEvent.new(RunEvent.Type.WILD_RANKS, Seats.NONE, rank, 0.0, ",".join(parts))
