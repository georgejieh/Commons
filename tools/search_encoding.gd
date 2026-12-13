class_name SearchEncoding
extends RefCounted
## Writes one searched decision as the packed arrays the native search reads: the rule sets,
## the weights, the position with its candidates and seat tables, and the sampled deals.
## `native/search/src/decision.rs` reads the same layout.

## Value written for a play with no wild card standing in.
const NO_SPENT: int = -1
## Integers written per play.
const PATTERN_LENGTH: int = 8


## Returns the distinct rule sets the table's seats play under, in first-use order.
static func rule_sets(table: BotTable) -> Array[RuleSet]:
	var found: Array[RuleSet] = []
	for seat_table: BotTable in seat_tables(table):
		if not found.has(seat_table.rules):
			found.append(seat_table.rules)
	return found


## Returns the tables a rollout reads: the table itself when every seat plays alike,
## otherwise each seat's before a bomb, then each seat's after one.
static func seat_tables(table: BotTable) -> Array[BotTable]:
	var tables: Array[BotTable] = []
	if table.is_uniform():
		tables.append(table)
		return tables
	for after_bomb: bool in [false, true]:
		for seat: int in Seats.COUNT:
			tables.append(table.as_seat(seat, after_bomb))
	return tables


## Returns the rule-set count, then each rule set's fourteen parameters, its number of wild
## ranks and the wild ranks.
static func rules(table: BotTable) -> PackedInt64Array:
	var found: Array[RuleSet] = rule_sets(table)
	var values: PackedInt64Array = PackedInt64Array([found.size()])
	for rule_set: RuleSet in found:
		values.append_array(_rule_values(rule_set))
	return values


## Returns the weights a rollout reads: memo cap, round penalty, rank offset, win value,
## block cards, runaway cards, step limit, then the type bonus per play type.
static func weights(bot_weights: BotWeights) -> PackedFloat64Array:
	var values: PackedFloat64Array = PackedFloat64Array(
		[
			bot_weights.memo_cap,
			bot_weights.round_penalty,
			bot_weights.rank_offset,
			bot_weights.win_value,
			bot_weights.block_cards,
			bot_weights.runaway_cards,
			bot_weights.search_step_limit,
		]
	)
	for bonus: float in bot_weights.type_bonus:
		values.append(bonus)
	return values


## Returns each seat's bonus per Pattern.Type, seat by seat, for the native search to read
## after the weights; a seat with no row or an empty one gets zeros.
static func type_biases(rows: Array[PackedFloat32Array]) -> PackedFloat64Array:
	var values: PackedFloat64Array = PackedFloat64Array()
	for seat: int in Seats.COUNT:
		var row: PackedFloat32Array = rows[seat] if seat < rows.size() else PackedFloat32Array()
		for type: int in Pattern.Type.size():
			values.append(row[type] if type < row.size() else 0.0)
	return values


## Returns the position: landlord, seat, trick owner, passes, bomb flag, seat-table count,
## a flag and the play on the table, the candidates, then each seat table's rule-set index,
## rank order and standings.
static func position(bot_position: BotPosition, candidates: Array[Pattern]) -> PackedInt64Array:
	var public: PublicView = bot_position.view.public
	var table: BotTable = bot_position.table
	var tables: Array[BotTable] = seat_tables(table)
	var values: PackedInt64Array = PackedInt64Array(
		[
			public.landlord,
			bot_position.seat,
			bot_position.trick_owner(),
			bot_position.passes_on_table(),
			1 if table.bombed else 0,
			tables.size(),
			0 if public.current_play == null else 1,
		]
	)
	if public.current_play == null:
		var none: PackedInt64Array = PackedInt64Array()
		none.resize(PATTERN_LENGTH)
		values.append_array(none)
	else:
		values.append_array(pattern(public.current_play))
	values.append(candidates.size())
	for candidate: Pattern in candidates:
		values.append_array(pattern(candidate))
	var found: Array[RuleSet] = rule_sets(table)
	for seat_table: BotTable in tables:
		values.append(found.find(seat_table.rules))
		values.append_array(PackedInt64Array(Array(seat_table.rank_map)))
		values.append_array(PackedInt64Array(Array(seat_table.standing)))
	return values


## Returns what the native search deals the unseen cards from, as ExpertSearch.deal_unseen
## reads it: the search seed, the length of the play history, each seat's hand size, a flag
## per seat for an exposed hand, then per-rank counts of the seat's own hand, the unseen
## cards, the kitty, every card the landlord has played, and each seat's exposed hand.
static func deal(bot_position: BotPosition) -> PackedInt64Array:
	var view: SeatView = bot_position.view
	var public: PublicView = view.public
	var values: PackedInt64Array = PackedInt64Array(
		[bot_position.config.search_seed, public.history.size()]
	)
	for seat: int in Seats.COUNT:
		values.append(public.remaining[seat])
	for seat: int in Seats.COUNT:
		values.append(1 if view.exposed.has(seat) else 0)
	var landlord_played: PackedByteArray = PackedByteArray()
	landlord_played.resize(Ranks.COUNT)
	for play: PublicPlay in public.history:
		if play.seat == public.landlord and play.pattern.type != Pattern.Type.PASS:
			for rank: int in Ranks.COUNT:
				landlord_played[rank] += play.counts[rank]
	for counts: PackedByteArray in [
		view.own_counts, bot_position.unseen, public.kitty_counts, landlord_played
	]:
		values.append_array(PackedInt64Array(Array(counts)))
	var none: PackedInt64Array = PackedInt64Array()
	none.resize(Ranks.COUNT)
	for seat: int in Seats.COUNT:
		if view.exposed.has(seat):
			values.append_array(PackedInt64Array(Array(view.exposed[seat])))
		else:
			values.append_array(none)
	return values


## Returns every play and pass of the round so far, in order, each as the seat, the play
## (`pattern`) and the per-rank counts of the cards it spent, zeros for a pass.
static func history(public: PublicView) -> PackedInt64Array:
	var values: PackedInt64Array = PackedInt64Array()
	var none: PackedInt64Array = PackedInt64Array()
	none.resize(Ranks.COUNT)
	for play: PublicPlay in public.history:
		values.append(play.seat)
		values.append_array(pattern(play.pattern))
		if play.counts.size() == Ranks.COUNT:
			values.append_array(PackedInt64Array(Array(play.counts)))
		else:
			values.append_array(none)
	return values


## Returns the sampled deals, each three hands of per-rank counts in seat order.
static func hands(samples: Array[Array]) -> PackedByteArray:
	var bytes: PackedByteArray = PackedByteArray()
	for sample: Array in samples:
		for hand: PackedByteArray in sample:
			bytes.append_array(hand)
	return bytes


## Returns a play as type, main rank, chain length, card count, key, main-wild flag, the
## kickers' count key, and the spent count key or NO_SPENT.
static func pattern(play: Pattern) -> PackedInt64Array:
	var kickers: PackedByteArray = PackedByteArray()
	kickers.resize(Ranks.COUNT)
	for rank: int in play.kicker_ranks:
		kickers[rank] += 1
	var spent: int = NO_SPENT if play.spent.is_empty() else CountKey.encode(play.spent)
	return PackedInt64Array(
		[
			play.type,
			play.main_rank,
			play.chain_length,
			play.card_count,
			play.key,
			1 if play.main_wild else 0,
			CountKey.encode(kickers),
			spent,
		]
	)


static func _rule_values(rule_set: RuleSet) -> PackedInt64Array:
	var flags: Array[bool] = [
		rule_set.two_may_chain(),
		rule_set.single_wings_allowed(),
		rule_set.pair_wings_allowed(),
		rule_set.single_wings_may_pair(),
		rule_set.joker_or_two_may_be_wing(),
		rule_set.rocket_may_be_kicker(),
		rule_set.four_two_singles_allowed(),
		rule_set.four_two_pairs_allowed(),
		rule_set.four_two_singles_may_share_rank(),
		rule_set.five_plus_is_bomb(),
		rule_set.rocket_above_wild_bomb(),
	]
	var values: PackedInt64Array = PackedInt64Array(
		[
			rule_set.min_straight_length(),
			rule_set.min_pair_chain_length(),
			rule_set.min_airplane_length(),
		]
	)
	for flag: bool in flags:
		values.append(1 if flag else 0)
	var wild: Array[int] = rule_set.wild_ranks()
	values.append(wild.size())
	for rank: int in wild:
		values.append(rank)
	return values
