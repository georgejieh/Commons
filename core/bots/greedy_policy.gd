class_name GreedyPolicy
extends RefCounted
## Easy tier policy: leads its lowest rank with as many cards as it can, and answers with the
## lowest play that beats the table. Bombs wait until an opponent is about to go out.


## Returns the Easy tier's lead or reply for the position.
static func choose(
	view: SeatView, legal: Array[Pattern], table: BotTable, config: BotConfig
) -> BotPlay:
	if view.public.current_play == null:
		return BotPlay.new(_lowest_longest(legal, table), BotRationale.Code.GREEDY)
	var landlord: int = view.public.landlord
	var fewest: int = BotPosition.NO_CARDS
	for other: int in Seats.COUNT:
		var is_rival: bool = other != view.seat and (view.seat == landlord or other == landlord)
		if is_rival and view.public.remaining[other] < fewest:
			fewest = view.public.remaining[other]
	var bombs_open: bool = fewest <= config.weights.block_cards
	var lowest: Pattern = null
	for move: Pattern in legal:
		var is_gated: bool = move.is_bomb() and not bombs_open
		if not is_gated and (lowest == null or _is_better_answer(move, lowest)):
			lowest = move
	if lowest == null:
		return BotPlay.new(Pattern.pass_play(), BotRationale.Code.PASS_NOTHING_BEATS)
	return BotPlay.new(lowest, BotRationale.Code.GREEDY)


static func _is_better_answer(move: Pattern, other: Pattern) -> bool:
	if move.is_bomb() != other.is_bomb():
		return other.is_bomb()
	return move.key < other.key


static func _lowest_longest(legal: Array[Pattern], table: BotTable) -> Pattern:
	var best: Pattern = legal[0]
	for move: Pattern in legal:
		var rank: int = table.rank_map[move.main_rank]
		var best_rank: int = table.rank_map[best.main_rank]
		var is_lower: bool = rank < best_rank
		var is_longer: bool = rank == best_rank and move.card_count > best.card_count
		if (is_lower or is_longer) and not move.is_bomb():
			best = move
	return best
