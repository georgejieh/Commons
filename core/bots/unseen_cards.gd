class_name UnseenCards
extends RefCounted
## Counts the cards a seat has not seen: the deck as the seat knows it, minus its own hand
## and every card played. The kitty stays unseen until played. A rank seen more often than
## the seat knew of (another seat's plot card) is clamped to zero unseen.


## Returns the per-rank count of cards the seat has not seen, never below zero.
static func from_view(view: SeatView) -> PackedByteArray:
	var seen: PackedByteArray = view.own_counts.duplicate()
	for play: PublicPlay in view.public.history:
		if play.pattern.type != Pattern.Type.PASS:
			for rank: int in Ranks.COUNT:
				seen[rank] += play.counts[rank]
	var unseen: PackedByteArray = PackedByteArray()
	unseen.resize(Ranks.COUNT)
	for rank: int in Ranks.COUNT:
		unseen[rank] = maxi(0, view.deck_counts[rank] - seen[rank])
	return unseen


## Returns a bit mask with a bit set for each rank that has a nonzero count.
static func mask_of(counts: PackedByteArray) -> int:
	var mask: int = 0
	for rank: int in Ranks.COUNT:
		if counts[rank] > 0:
			mask |= 1 << rank
	return mask
