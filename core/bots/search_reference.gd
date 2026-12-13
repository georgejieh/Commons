class_name SearchReference
extends RefCounted
## The rollout in GDScript that the native search is checked against: deals the unseen cards
## consistently with public information and plays a deal out with the Medium policy at
## every seat. Tools compare the library's deals and results with these.


## Returns 1 if the seat's side wins after `move` on the deal `hands`, else 0. If `stop`
## expires the rollout ends early and the result is meaningless.
static func roll(
	position: BotPosition, hands: Array[PackedByteArray], move: Pattern, stop: BotBudget
) -> int:
	var copies: Array[PackedByteArray] = []
	for hand: PackedByteArray in hands:
		copies.append(hand.duplicate())
	var view: SeatView = position.view
	var rollout: Rollout = Rollout.new(
		copies,
		view.public.landlord,
		position.seat,
		view.public.current_play,
		position.trick_owner(),
		position.passes_on_table(),
		position.table,
		position.config.rollout_config(),
		view.deck_counts
	)
	rollout.step(move)
	var winner: int = rollout.play_out(position.config.weights.search_step_limit, stop)
	var landlord_won: bool = winner == view.public.landlord
	return 1 if winner != Seats.NONE and landlord_won == position.is_landlord() else 0


## Deals the unseen cards to the other seats by hand size, giving the landlord the unplayed
## kitty and keeping exposed hands as shown. Returns an empty array if the counts cannot
## fit, which plot cards can cause.
static func deal_unseen(position: BotPosition, sample: int) -> Array[PackedByteArray]:
	var view: SeatView = position.view
	var pool: PackedByteArray = PackedByteArray()
	for rank: int in Ranks.COUNT:
		for _copy: int in position.unseen[rank]:
			pool.append(rank)
	var hands: Array[PackedByteArray] = []
	for _seat: int in Seats.COUNT:
		var empty: PackedByteArray = PackedByteArray()
		empty.resize(Ranks.COUNT)
		hands.append(empty)
	hands[position.seat] = view.own_counts.duplicate()
	# An exposed hand (Glass Walls) is used as it is, never sampled.
	for shown_seat: int in view.exposed:
		hands[shown_seat] = view.exposed[shown_seat].duplicate()
		for rank: int in Ranks.COUNT:
			for _copy: int in hands[shown_seat][rank]:
				var pool_index: int = pool.find(rank)
				if pool_index >= 0:
					pool.remove_at(pool_index)
	var landlord: int = view.public.landlord
	if not position.is_landlord() and not view.exposed.has(landlord):
		_give_kitty(position, pool, hands[landlord])
	var stream: RandomStream = RandomStream.new(_sample_seed(position, sample))
	for seat: int in Seats.COUNT:
		if (
			seat != position.seat
			and not _fill(hands[seat], view.public.remaining[seat], pool, stream)
		):
			return []
	return hands


static func _fill(
	hand: PackedByteArray, size: int, pool: PackedByteArray, stream: RandomStream
) -> bool:
	var needed: int = size
	for rank: int in Ranks.COUNT:
		needed -= hand[rank]
	if needed < 0 or needed > pool.size():
		return false
	for _card: int in needed:
		var pick: int = stream.next_int(0, pool.size() - 1)
		hand[pool[pick]] += 1
		pool.remove_at(pick)
	return true


static func _give_kitty(
	position: BotPosition, pool: PackedByteArray, hand: PackedByteArray
) -> void:
	var view: SeatView = position.view
	var kept: PackedByteArray = view.public.kitty_counts.duplicate()
	for play: PublicPlay in view.public.history:
		if play.seat == view.public.landlord and play.pattern.type != Pattern.Type.PASS:
			for rank: int in Ranks.COUNT:
				kept[rank] -= mini(kept[rank], play.counts[rank])
	for rank: int in Ranks.COUNT:
		for _copy: int in kept[rank]:
			var pool_index: int = pool.find(rank)
			if pool_index >= 0:
				pool.remove_at(pool_index)
				hand[rank] += 1


static func _sample_seed(position: BotPosition, sample: int) -> int:
	var view: SeatView = position.view
	var state: int = CountKey.encode(view.own_counts) ^ (view.public.history.size() << 8)
	return position.config.search_seed ^ state ^ (sample * RandomStreams.FNV_PRIME)
