class_name LeadPolicy
extends RefCounted
## Chooses a bot's lead by the first rule that applies. Danger rules narrow the moves that
## later rules choose from.

## An opponent holding one card goes out over any single that is not high enough.
const ONE_CARD: int = 1
## Hand size of an opponent or teammate close to going out.
const TWO_CARDS: int = 2
## Rank below which a card counts as low and is led first.
const LOW_LIMIT_RANK: int = Ranks.TEN


## Returns the lead by the first rule that applies.
static func choose(position: BotPosition, legal: Array[Pattern]) -> BotPlay:
	var out_play: Pattern = position.going_out(legal)
	if out_play != null:
		return BotPlay.new(out_play, BotRationale.Code.GO_OUT)
	if position.forced_win():
		var forced_move: Pattern = _forced_lead(position, legal)
		if forced_move != null:
			return BotPlay.new(forced_move, BotRationale.Code.FORCED_WIN)
	var safe_moves: Array[Pattern] = _safe_moves(position, legal)
	if position.teammate_cards <= TWO_CARDS:
		var feed_move: Pattern = _feed_teammate(position, safe_moves)
		if feed_move != null:
			return BotPlay.new(feed_move, BotRationale.Code.FEED_TEAMMATE)
	var role_feed: Pattern = SeatRole.feed_lead(position, safe_moves)
	if role_feed != null:
		return BotPlay.new(role_feed, BotRationale.Code.FEED_TEAMMATE)
	var weakest: Pattern = _weakest_group(position, safe_moves)
	if weakest != null:
		return BotPlay.new(weakest, BotRationale.Code.WEAKEST_GROUP)
	return BotPlay.new(_best_scored(position, safe_moves), BotRationale.Code.BEST_SCORE)


static func _forced_lead(position: BotPosition, legal: Array[Pattern]) -> Pattern:
	for index: int in position.groups.size():
		if position.controls.flags[index]:
			var move: Pattern = _usable(position, position.groups[index], legal)
			if move != null:
				return move
	return null


static func _safe_moves(position: BotPosition, legal: Array[Pattern]) -> Array[Pattern]:
	var moves: Array[Pattern] = legal
	if not position.config.reads_the_table():
		return moves
	if position.opponent_cards == ONE_CARD:
		moves = _without_low(position, moves, Pattern.Type.SINGLE, Pattern.SINGLE_WIDTH)
	elif position.opponent_cards == TWO_CARDS:
		moves = _without_low(position, moves, Pattern.Type.PAIR, Pattern.PAIR_WIDTH)
	return moves


# Drops plays of `type` that cards an opponent could hold beat. If none remain, keeps the
# highest.
static func _without_low(
	position: BotPosition, moves: Array[Pattern], type: Pattern.Type, width: int
) -> Array[Pattern]:
	var kept: Array[Pattern] = []
	var highest: Pattern = null
	for move: Pattern in moves:
		if move.type != type:
			kept.append(move)
			continue
		if (
			highest == null
			or position.rank_of(move.main_rank) > position.rank_of(highest.main_rank)
		):
			highest = move
		if _is_top(position, move.main_rank, width):
			kept.append(move)
	if kept.is_empty() and highest != null:
		kept.append(highest)
	return kept


static func _is_top(position: BotPosition, rank: int, width: int) -> bool:
	for other: int in Ranks.COUNT:
		var could_answer: bool = position.could_hold(other, width)
		if could_answer and position.outranked(other, rank):
			return false
	return true


static func _feed_teammate(position: BotPosition, moves: Array[Pattern]) -> Pattern:
	var wanted: Pattern.Type = Pattern.Type.SINGLE
	if position.teammate_cards == TWO_CARDS:
		wanted = Pattern.Type.PAIR
	var lowest: Pattern = null
	for move: Pattern in moves:
		if move.type == wanted and _is_lower(position, move, lowest):
			lowest = move
	if lowest == null and wanted == Pattern.Type.PAIR:
		for move: Pattern in moves:
			if move.type == Pattern.Type.SINGLE and _is_lower(position, move, lowest):
				lowest = move
	return lowest


static func _weakest_group(position: BotPosition, moves: Array[Pattern]) -> Pattern:
	var best: Pattern = null
	var best_low: int = -1
	for index: int in position.groups.size():
		if position.controls.flags[index]:
			continue
		var move: Pattern = _usable(position, position.groups[index], moves)
		if move == null:
			continue
		var low_count: int = _low_cards(position, move)
		if low_count > best_low or (low_count == best_low and _is_lower(position, move, best)):
			best = move
			best_low = low_count
	return best


static func _low_cards(position: BotPosition, move: Pattern) -> int:
	var counts: PackedByteArray = move.spent_counts()
	var low_count: int = 0
	for rank: int in Ranks.COUNT:
		if position.rank_of(rank) < position.rank_of(LOW_LIMIT_RANK):
			low_count += counts[rank]
	return low_count


static func _is_lower(position: BotPosition, move: Pattern, other: Pattern) -> bool:
	if other == null:
		return true
	return position.rank_of(move.main_rank) < position.rank_of(other.main_rank)


# Returns the legal move matching `group`. A 2 or joker is never used as a kicker, so a
# group carrying one is played without kickers.
static func _usable(position: BotPosition, group: Pattern, moves: Array[Pattern]) -> Pattern:
	var wanted: Pattern = group
	for kicker: int in group.kicker_ranks:
		if position.rank_of(kicker) >= Ranks.TWO:
			wanted = _bare(group)
			break
	for move: Pattern in moves:
		if move.same_reading(wanted):
			return move
	return null


static func _bare(group: Pattern) -> Pattern:
	var type: Pattern.Type = Pattern.Type.TRIO
	if group.chain_length > 1:
		type = Pattern.Type.AIRPLANE
	var body: int = group.card_count - group.kicker_ranks.size()
	var effective: int = group.effective_rank()
	var kickers: PackedByteArray = PackedByteArray()
	return Pattern.new(type, group.main_rank, group.chain_length, body, kickers, effective)


static func _best_scored(position: BotPosition, moves: Array[Pattern]) -> Pattern:
	var best: Pattern = moves[0]
	var best_score: float = -INF
	for move: Pattern in moves:
		var score: float = position.scorer.score_play(move)
		if score > best_score:
			best_score = score
			best = move
	return best
