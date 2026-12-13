class_name FollowPolicy
extends RefCounted
## Chooses a bot's reply to the play on the table.


## Returns the reply to the play on the table by the first rule that applies; a pass counts.
static func choose(position: BotPosition, legal: Array[Pattern]) -> BotPlay:
	var out_play: Pattern = position.going_out(legal)
	if out_play != null:
		return BotPlay.new(out_play, BotRationale.Code.GO_OUT)
	if _leaves_it_to_teammate(position):
		return _on_teammate(position, legal)
	var moves: Array[Pattern] = _without_teammate_bombs(position, legal)
	if position.forced_win() and position.config.reads_the_table():
		var take: Pattern = _take_with_control(position, moves)
		if take != null:
			return BotPlay.new(take, BotRationale.Code.FORCED_WIN)
	var is_endgame: bool = position.opponent_cards <= position.config.weights.block_cards
	if is_endgame and position.config.reads_the_table():
		var blocking_move: Pattern = _block(position, moves)
		if blocking_move != null:
			return BotPlay.new(blocking_move, BotRationale.Code.BLOCK_OPPONENT)
	var landlord_block: Pattern = SeatRole.block_landlord_single(position, moves)
	if landlord_block != null:
		return BotPlay.new(landlord_block, BotRationale.Code.BLOCK_LANDLORD)
	return _best_response(position, _gated(position, moves))


## Returns the moves a search may weigh: those the gates leave open, or none when the bot
## leaves its teammate's trick alone.
static func open_moves(position: BotPosition, legal: Array[Pattern]) -> Array[Pattern]:
	if _leaves_it_to_teammate(position):
		return []
	return _gated(position, _without_teammate_bombs(position, legal))


static func _spite(position: BotPosition) -> float:
	return position.config.grudge * position.config.memory[position.trick_owner()]


# A grudge against the teammate who owns the trick makes covering for them less likely:
# team cooperation is divided by one plus the spite.
static func _leaves_it_to_teammate(position: BotPosition) -> bool:
	var teammate_owns: bool = position.trick_owner() == position.teammate
	if not teammate_owns:
		return false
	return position.roll() < position.config.team_cooperation() / (1.0 + _spite(position))


static func _without_teammate_bombs(position: BotPosition, legal: Array[Pattern]) -> Array[Pattern]:
	if position.trick_owner() != position.teammate:
		return legal
	var kept: Array[Pattern] = []
	for move: Pattern in legal:
		if not move.is_bomb():
			kept.append(move)
	return kept


static func _gated(position: BotPosition, moves: Array[Pattern]) -> Array[Pattern]:
	return SeatRole.saved_for_later(position, _ungated(position, moves))


static func _on_teammate(position: BotPosition, legal: Array[Pattern]) -> BotPlay:
	var play: Pattern = position.view.public.current_play
	var weights: BotWeights = position.config.weights
	# The teammate's card in the teammate's own rank order.
	var teammate_rank: int = position.table.map_of(position.teammate)[play.main_rank]
	var is_weak: bool = teammate_rank < weights.weak_teammate_rank
	if (
		position.plays_a_role()
		and position.is_upstream()
		and is_weak
		and play.type == Pattern.Type.SINGLE
	):
		for move: Pattern in legal:
			var high_enough: bool = position.rank_of(move.main_rank) >= weights.block_low_rank
			var below_two: bool = position.rank_of(move.main_rank) < Ranks.TWO
			if move.type == play.type and high_enough and below_two:
				return BotPlay.new(move, BotRationale.Code.BLOCK_FOR_TEAMMATE)
	return BotPlay.new(Pattern.pass_play(), BotRationale.Code.PASS_TEAMMATE)


static func _take_with_control(position: BotPosition, legal: Array[Pattern]) -> Pattern:
	for index: int in position.groups.size():
		if position.controls.flags[index]:
			for move: Pattern in legal:
				if move.same_reading(position.groups[index]):
					return move
	return null


static func _block(position: BotPosition, legal: Array[Pattern]) -> Pattern:
	var strongest: Pattern = null
	var safest: Pattern = null
	var bomb: Pattern = null
	var groups: Array[Pattern] = []
	for move: Pattern in legal:
		if move.is_bomb():
			if bomb == null:
				bomb = move
			continue
		groups.assign([move])
		var answers: Controls = position.read_groups(groups)
		if answers.flags[0] and (safest == null or move.key < safest.key):
			safest = move
		if strongest == null or move.key > strongest.key:
			strongest = move
	if safest != null:
		return safest
	return strongest if strongest != null else bomb


static func _ungated(position: BotPosition, legal: Array[Pattern]) -> Array[Pattern]:
	var open_high: bool = _high_cards_open(position)
	var open_bombs: bool = _bombs_open(position)
	var kept: Array[Pattern] = []
	for move: Pattern in legal:
		if move.is_bomb():
			if open_bombs:
				kept.append(move)
		elif (
			move.type != Pattern.Type.SINGLE
			or position.rank_of(move.main_rank) < Ranks.TWO
			or open_high
		):
			kept.append(move)
	return kept


static func _high_cards_open(position: BotPosition) -> bool:
	var landlord: int = position.view.public.landlord
	var blocks_landlord: bool = not position.is_landlord() and position.trick_owner() == landlord
	var stops_opponent: bool = position.opponent_cards <= position.config.weights.block_cards
	return blocks_landlord or stops_opponent or position.forced_win()


static func _bombs_open(position: BotPosition) -> bool:
	if position.forced_win() or position.opponent_cards <= position.config.weights.block_cards:
		return true
	var landlord_cards: int = position.view.public.remaining[position.view.public.landlord]
	var bar: float = position.config.weights.runaway_cards + position.config.bomb_shift
	var is_runaway: bool = landlord_cards <= bar
	return is_runaway and not position.is_landlord()


static func _best_response(position: BotPosition, moves: Array[Pattern]) -> BotPlay:
	var best: Pattern = null
	var best_score: float = position.scorer.score_pass()
	var spite: float = _spite(position)
	for move: Pattern in moves:
		var score: float = position.scorer.score_play(move) + spite
		var is_tie: bool = best != null and is_equal_approx(score, best_score)
		if score > best_score or (is_tie and move.key < best.key):
			best = move
			best_score = score
	if best == null:
		return BotPlay.new(Pattern.pass_play(), BotRationale.Code.PASS_NOTHING_BEATS)
	return BotPlay.new(best, BotRationale.Code.BEST_SCORE)
