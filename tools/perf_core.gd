class_name PerfCore
extends RefCounted
## Builds the performance budget rows that need no window or run: hand classification, legal
## move generation, bot decisions and villager decisions through the native ranking. Every
## sample is seeded through RandomStream.

const FULL_HAND: int = 20
const MAX_RANDOM_CARDS: int = 20
## Games played to collect real plays for the classifier.
const PLAY_GAMES: int = 40
const BOT_TIERS: Array[String] = ["easy", "medium", "hard"]
const USEC_PER_MSEC: float = 1000.0
## The hand types the liking villager row likes.
const LIKED: Array[Pattern.Type] = [
	Pattern.Type.TRIO, Pattern.Type.TRIO_SINGLE, Pattern.Type.TRIO_PAIR
]

var _seed: int
var _rules: RuleSet = RuleSet.default_rules()
var _map: PackedByteArray = Ranks.identity_map()


func _init(first_seed: int) -> void:
	_seed = first_seed


## Returns the row for the time of `Classifier.classify` over `hands` calls, half on real
## plays from seeded games and half on random hands of 1 to 20 cards.
func classification(hands: int) -> PerfRow:
	var stream: RandomStream = RandomStream.new(RandomStreams.derive_seed(_seed, "perf_classify"))
	var plays: Array[PackedByteArray] = _real_plays()
	var usec: PackedFloat64Array = PackedFloat64Array()
	for index: int in hands:
		var counts: PackedByteArray
		if index % 2 == 0 and not plays.is_empty():
			counts = plays[stream.next_int(0, plays.size() - 1)]
		else:
			counts = _random_counts(stream, stream.next_int(1, MAX_RANDOM_CARDS))
		var started: int = Time.get_ticks_usec()
		Classifier.classify(counts, _rules, _map)
		usec.append(Time.get_ticks_usec() - started)
	var sorted_usec: PackedFloat64Array = ToolStats.sorted_of(usec)
	var p99: float = ToolStats.nearest_rank(sorted_usec, 99)
	var measured: String = (
		"median %.1f us, p99 %.1f us, worst %.1f us"
		% [ToolStats.nearest_rank(sorted_usec, 50), p99, sorted_usec[-1]]
	)
	return PerfRow.judged(
		"Hand classification",
		"under %.0f us per call (O(15))" % PerfLimits.CLASSIFY_MAX_USEC,
		measured,
		p99 < PerfLimits.CLASSIFY_MAX_USEC,
		"%d calls, %d real plays in the pool" % [hands, plays.size()],
		"judged on p99"
	)


## Returns the row for the time to generate every legal move for a random 20-card hand,
## leading and following.
func move_generation(hands: int) -> PerfRow:
	var stream: RandomStream = RandomStream.new(RandomStreams.derive_seed(_seed, "perf_movegen"))
	var usec: PackedFloat64Array = PackedFloat64Array()
	for index: int in hands:
		var counts: PackedByteArray = _random_counts(stream, FULL_HAND)
		var mask: int = _mask_of(counts)
		var current_play: Pattern = null
		if index % 2 == 1:
			current_play = _random_lead(stream)
		var started: int = Time.get_ticks_usec()
		MoveGenerator.generate(counts, mask, current_play, _rules, _map)
		usec.append(Time.get_ticks_usec() - started)
	var sorted_usec: PackedFloat64Array = ToolStats.sorted_of(usec)
	var median: float = ToolStats.nearest_rank(sorted_usec, 50)
	return PerfRow.judged(
		"Legal moves, 20-card hand",
		"median under %.0f us" % PerfLimits.MOVEGEN_MEDIAN_MAX_USEC,
		"median %.0f us, p99 %.0f us" % [median, ToolStats.nearest_rank(sorted_usec, 99)],
		median < PerfLimits.MOVEGEN_MEDIAN_MAX_USEC,
		"%d hands, half leading and half following" % hands
	)


## Returns one row per tier from Easy to Hard. Each tier plays seeded deals in all three
## seats through SelfPlay with a clock, so every decision is timed.
func bots(deals: int) -> Array[PerfRow]:
	var rows: Array[PerfRow] = []
	for tier_name: String in BOT_TIERS:
		rows.append(_bot_row(tier_name, deals))
	return rows


## Returns the rows for a villager's decision through PlayRanker, blocking, as the game makes
## it: an Expert, whose ranking infers the deals, and a Hard villager with a liking. Each plays
## `deals` seeded deals in all three seats with every decision timed. Not measured when the
## native library is not loaded.
func villagers(deals: int) -> Array[PerfRow]:
	var hard: BotConfig = BotConfig.new(BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.HARD)
	hard.liking.resize(Pattern.Type.size())
	for type: Pattern.Type in LIKED:
		hard.liking[type] = BotConfig.TABLE.liking[Personality.Level.HIGH]
	return [
		_villager_row(
			"Villager decision, Expert",
			BotConfig.new(BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.EXPERT),
			deals
		),
		_villager_row("Villager decision, Hard with a liking", hard, deals),
	]


func _villager_row(row_name: String, config: BotConfig, deals: int) -> PerfRow:
	var ranker: PlayRanker = PlayRanker.new()
	if not ranker.has_library():
		return PerfRow.unmeasured(row_name, PerfLimits.villager_budget(), "no native library")
	var table: SeatRules = SeatRules.uniform(_rules, _map)
	var usec: PackedFloat64Array = PackedFloat64Array()
	var illegal: int = 0
	for index: int in deals:
		var seeded: BotConfig = config.copy()
		seeded.search_seed = _seed + index
		var seats: Array[BotConfig] = [seeded, seeded, seeded]
		var result: SelfPlayResult = SelfPlay.play_round(
			SelfPlay.deal_from_seed(_seed + index),
			0,
			seats,
			table,
			Time.get_ticks_usec,
			ranker.decide
		)
		illegal += result.illegal_actions
		for decision_time: int in result.decision_usec:
			usec.append(decision_time)
	if usec.is_empty():
		return PerfRow.unmeasured(row_name, PerfLimits.villager_budget(), "no deals asked for")
	var sorted_usec: PackedFloat64Array = ToolStats.sorted_of(usec)
	var p99_ms: float = ToolStats.nearest_rank(sorted_usec, 99) / USEC_PER_MSEC
	return PerfRow.judged(
		row_name,
		PerfLimits.villager_budget(),
		(
			"median %.1f ms, p99 %.1f ms, worst %.1f ms"
			% [
				ToolStats.nearest_rank(sorted_usec, 50) / USEC_PER_MSEC,
				p99_ms,
				sorted_usec[-1] / USEC_PER_MSEC
			]
		),
		p99_ms < PerfLimits.VILLAGER_P99_MAX_MS and illegal == 0,
		"%d decisions over %d deals" % [sorted_usec.size(), deals],
		"" if illegal == 0 else "%d illegal actions" % illegal
	)


func _bot_row(tier_name: String, deals: int) -> PerfRow:
	var tier: BotConfig.Tier = TournamentRun.CONFIGS[tier_name]
	var table: SeatRules = SeatRules.uniform(_rules, _map)
	var usec: PackedFloat64Array = PackedFloat64Array()
	var illegal: int = 0
	for index: int in deals:
		var config: BotConfig = BotConfig.new(BotConfig.DEFAULT_WEIGHTS, tier, _seed + index)
		var seats: Array[BotConfig] = [config, config, config]
		var result: SelfPlayResult = SelfPlay.play_round(
			SelfPlay.deal_from_seed(_seed + index), 0, seats, table, Time.get_ticks_usec
		)
		illegal += result.illegal_actions
		for decision_time: int in result.decision_usec:
			usec.append(decision_time)
	var sorted_usec: PackedFloat64Array = ToolStats.sorted_of(usec)
	var median_ms: float = ToolStats.nearest_rank(sorted_usec, 50) / USEC_PER_MSEC
	var p99_ms: float = ToolStats.nearest_rank(sorted_usec, 99) / USEC_PER_MSEC
	var within_budget: bool = (
		not sorted_usec.is_empty()
		and median_ms < PerfLimits.BOT_MEDIAN_MAX_MS
		and p99_ms < PerfLimits.BOT_P99_MAX_MS
		and illegal == 0
	)
	return PerfRow.judged(
		"Bot decision, %s" % tier_name.capitalize(),
		(
			"median under %.0f ms, p99 under %.0f ms"
			% [PerfLimits.BOT_MEDIAN_MAX_MS, PerfLimits.BOT_P99_MAX_MS]
		),
		(
			"median %.2f ms, p99 %.2f ms, worst %.2f ms"
			% [
				median_ms,
				p99_ms,
				(sorted_usec[-1] if not sorted_usec.is_empty() else 0.0) / USEC_PER_MSEC
			]
		),
		within_budget,
		"%d decisions over %d deals" % [sorted_usec.size(), deals],
		"" if illegal == 0 else "%d illegal actions" % illegal
	)


## Returns the rank counts of every non-pass play in a few seeded Medium games.
func _real_plays() -> Array[PackedByteArray]:
	var plays: Array[PackedByteArray] = []
	var config: BotConfig = BotConfig.new(BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.MEDIUM, _seed)
	var seats: Array[BotConfig] = [config, config, config]
	var table: SeatRules = SeatRules.uniform(_rules, _map)
	for index: int in PLAY_GAMES:
		var result: SelfPlayResult = SelfPlay.play_round(
			SelfPlay.deal_from_seed(_seed + index), 0, seats, table
		)
		for play: PublicPlay in result.history:
			if not play.pattern.type == Pattern.Type.PASS:
				plays.append(play.counts)
	return plays


func _random_lead(stream: RandomStream) -> Pattern:
	var counts: PackedByteArray = _random_counts(stream, FULL_HAND)
	var moves: Array[Pattern] = MoveGenerator.generate(counts, _mask_of(counts), null, _rules, _map)
	return moves[stream.next_int(0, moves.size() - 1)]


func _random_counts(stream: RandomStream, cards: int) -> PackedByteArray:
	var plain: Deck = Deck.new()
	var deck: PackedInt32Array = PackedInt32Array(range(Deck.SIZE))
	var result: PackedByteArray = PackedByteArray()
	result.resize(Ranks.COUNT)
	for index: int in cards:
		var pick: int = stream.next_int(index, deck.size() - 1)
		var card: int = deck[pick]
		deck[pick] = deck[index]
		deck[index] = card
		result[plain.rank_of(card)] += 1
	return result


func _mask_of(counts: PackedByteArray) -> int:
	var mask: int = 0
	for rank: int in Ranks.COUNT:
		mask |= (1 << rank) if counts[rank] > 0 else 0
	return mask
