class_name SeatRole
extends RefCounted
## Role rules for the peasant seats. The upstream peasant (just before the landlord) blocks
## the landlord's singles and feeds its teammate; the downstream peasant sheds cheaply and
## saves controls.


## Returns the upstream seat's answer to the landlord's single: its lowest card at or above
## the block rank, or null when it has none or the position does not apply.
static func block_landlord_single(position: BotPosition, legal: Array[Pattern]) -> Pattern:
	var play: Pattern = position.view.public.current_play
	var from_landlord: bool = position.trick_owner() == position.view.public.landlord
	var can_block: bool = position.plays_a_role() and position.is_upstream()
	if not can_block or not from_landlord or play.type != Pattern.Type.SINGLE:
		return null
	var low_rank: int = position.config.weights.block_low_rank
	var lowest: Pattern = null
	for move: Pattern in legal:
		var rank: int = position.rank_of(move.main_rank)
		if move.type == Pattern.Type.SINGLE and rank <= Ranks.TWO and rank >= low_rank:
			if lowest == null or move.key < lowest.key:
				lowest = move
	return lowest


## Returns `moves` without single aces and above for the downstream seat, which saves its
## controls short of a forced win. Other seats keep every move.
static func saved_for_later(position: BotPosition, moves: Array[Pattern]) -> Array[Pattern]:
	if not position.plays_a_role() or position.is_upstream() or position.forced_win():
		return moves
	var kept: Array[Pattern] = []
	for move: Pattern in moves:
		if move.type != Pattern.Type.SINGLE or position.rank_of(move.main_rank) < Ranks.ACE:
			kept.append(move)
	return kept


## Returns the upstream seat's lead, its lowest loose single or pair, or null.
static func feed_lead(position: BotPosition, moves: Array[Pattern]) -> Pattern:
	if not position.plays_a_role() or not position.is_upstream():
		return null
	var lowest: Pattern = null
	for index: int in position.groups.size():
		var group: Pattern = position.groups[index]
		var is_loose: bool = group.type == Pattern.Type.SINGLE or group.type == Pattern.Type.PAIR
		if not is_loose or position.controls.flags[index]:
			continue
		for move: Pattern in moves:
			if move.same_reading(group) and (lowest == null or move.key < lowest.key):
				lowest = move
	return lowest
