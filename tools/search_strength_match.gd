class_name SearchStrengthMatch
extends RefCounted
## Plays seeded duplicate deals between side A and side B under the real round rules and
## tallies A's results. Every seat decides as the game's villagers do, through PlayRanker,
## unless `decide_a` decides for side A. The first decisions of a tier that takes stronger
## plays can also be searched the reference way through the native extension and in
## GDScript, to compare the two.

const NATIVE_METHOD: String = "roll_many"
## Side B's choices, by name.
const OPPONENTS: Dictionary[String, BotConfig.Tier] = {
	"medium": BotConfig.Tier.MEDIUM,
	"hard": BotConfig.Tier.HARD,
	"expert": BotConfig.Tier.EXPERT,
}
## The extension's class.
const NATIVE_CLASS: String = "NativeSearch"
## The landlord's seat in every game; bidding is not played.
const LANDLORD: int = 0

## Number of wild ranks in each game (0 to 2), drawn per deal as the tournament draws them.
var wild: int = 0
## True when five or more cards of a rank are a bomb.
var big_bombs: bool = false
## Games played.
var games: int = 0
## Games side A won.
var wins: int = 0
## Games A played as the landlord.
var landlord_games: int = 0
## Games A won as the landlord.
var landlord_wins: int = 0
## Games A played as the peasants.
var peasant_games: int = 0
## Games A won as the peasants.
var peasant_wins: int = 0
## A's share of the two games of each deal, 0, 0.5 or 1, deal by deal.
var deal_scores: PackedFloat64Array = PackedFloat64Array()
## Deal by deal, the seat that went out when A won as the peasants, else Seats.NONE.
var peasant_out_seats: PackedInt32Array = PackedInt32Array()
## Actions the round refused, or plays not among the legal moves.
var illegal: int = 0
## A's decisions through PlayRanker.
var decisions: int = 0
## A's decisions whose play is not its tier's policy play.
var overturned: int = 0
## Microseconds A's decisions spent in PlayRanker, the ranking included.
var decision_usec: int = 0
## Decisions searched the reference way and also played through SearchReference.roll.
var checked: int = 0
## Checked decisions whose native results differ from SearchReference.roll.
var differences: int = 0
## When valid, decides side A's plays in place of `decide`: takes the RoundState, the
## SeatRules and A's BotConfig seeded for the deal, and returns a BotPlay.
var decide_a: Callable = Callable()

var _native: Object
var _ranker: PlayRanker = PlayRanker.new()
var _side_a: BotConfig
var _side_b: BotConfig
var _check_left: int
var _last_winner: int = Seats.NONE


## Loads the extension at `extension` by path and returns a NativeSearch object, or null
## after printing why it could not.
static func load_native(extension: String) -> Object:
	var status: GDExtensionManager.LoadStatus = GDExtensionManager.load_extension(extension)
	var loaded: bool = (
		status in [GDExtensionManager.LOAD_STATUS_OK, GDExtensionManager.LOAD_STATUS_ALREADY_LOADED]
	)
	if not loaded or not ClassDB.class_exists(NATIVE_CLASS):
		printerr("Can't load %s (status %d)" % [extension, status])
		return null
	return ClassDB.instantiate(NATIVE_CLASS)


## Returns a copy of the default weights with the ranking settings the options give: --budget,
## --first, --keep, --margin, --oversample, --doubt, --partial (the doubt unless given) and
## --pool.
static func ranking_weights(options: ToolOptions) -> BotWeights:
	var stock: BotWeights = BotConfig.DEFAULT_WEIGHTS
	var weights: BotWeights = stock.duplicate() as BotWeights
	weights.rank_budget = options.integer("budget", stock.rank_budget, 1)
	weights.rank_first = options.integer("first", stock.rank_first, 1)
	weights.rank_keep = options.integer("keep", stock.rank_keep, 1)
	weights.expert_margin = options.number("margin", stock.expert_margin, 0.0, 1.0)
	weights.infer_oversample = options.integer("oversample", stock.infer_oversample, 0)
	weights.infer_doubt = options.number("doubt", stock.infer_doubt, 0.0, 1.0)
	weights.infer_partial = options.number("partial", weights.infer_doubt, 0.0, 1.0)
	weights.infer_pool = options.integer("pool", stock.infer_pool, 0)
	return weights


## `native` is the extension's NativeSearch object; the first `check` decisions of a tier
## that takes stronger plays, on either side, are also searched the reference way and
## compared.
func _init(native: Object, side_a: BotConfig, side_b: BotConfig, check: int) -> void:
	_native = native
	_side_a = side_a
	_side_b = side_b
	_check_left = check


## Plays the deal of `deal_seed` twice: A as landlord against two B, then B as landlord
## against two A. Each side's rankings seed their deals with `deal_seed`.
func play_deal(deal_seed: int) -> void:
	var deal: DealResult = SelfPlay.deal_from_seed(deal_seed)
	var table: SeatRules = table_for(deal_seed)
	var first: BotConfig = _seeded(_side_a, deal_seed)
	var second: BotConfig = _seeded(_side_b, deal_seed)
	var won: int = 0
	if _play(deal, table, [first, second, second], true):
		won += 1
		landlord_wins += 1
	if _play(deal, table, [second, first, first], false):
		won += 1
		peasant_wins += 1
		peasant_out_seats.append(_last_winner)
	else:
		peasant_out_seats.append(Seats.NONE)
	landlord_games += 1
	peasant_games += 1
	games += 2
	wins += won
	deal_scores.append(won / 2.0)


## Returns the seat rules every game of the deal plays under.
func table_for(deal_seed: int) -> SeatRules:
	var params: RuleParams = RuleSet.DEFAULT_PARAMS.copy()
	params.wild_ranks = TournamentRun.wild_ranks_for(deal_seed, wild)
	params.five_plus_is_bomb = params.five_plus_is_bomb or big_bombs
	return SeatRules.uniform(RuleSet.new(params), Ranks.identity_map())


## Returns the standard error of A's win rate, from the spread of its score per deal, since
## the two games of a deal share their cards.
func standard_error() -> float:
	var count: int = deal_scores.size()
	if count < 2:
		return 0.0
	var mean: float = 0.0
	for score: float in deal_scores:
		mean += score
	mean /= count
	var squares: float = 0.0
	for score: float in deal_scores:
		squares += (score - mean) * (score - mean)
	return sqrt(squares / (count - 1) / count)


## Returns the play `config` makes for the seat to act, through PlayRanker. Counts toward
## A's tallies when `is_a`.
func decide(round_state: RoundState, table: SeatRules, config: BotConfig, is_a: bool) -> BotPlay:
	var seat: int = round_state.seat_to_act()
	var legal: Array[Pattern] = round_state.legal_moves()
	var view: SeatView = round_state.view_for(seat)
	var bot_table: BotTable = BotTable.of_seat(table, seat)
	if _check_left > 0 and config.takes_stronger_plays():
		_check(SearchDecision.of(view, legal, bot_table, config))
	var started: int = Time.get_ticks_usec()
	var play: BotPlay = _ranker.decide(view, legal, bot_table, config)
	if is_a:
		decisions += 1
		decision_usec += Time.get_ticks_usec() - started
		var policy: BotPlay = Bot.decide_play(view, legal, bot_table, config, BotBudget.unlimited())
		if not policy.pattern.equals(play.pattern):
			overturned += 1
	return play


# Returns true when side A won the game. `a_landlord` says which side holds the landlord seat.
func _play(deal: DealResult, table: SeatRules, configs: Array[BotConfig], a_landlord: bool) -> bool:
	var round_state: RoundState = RoundState.new(deal, LANDLORD, table)
	for _action: int in SelfPlay.MAX_ACTIONS:
		if round_state.is_over():
			break
		var seat: int = round_state.seat_to_act()
		var legal: Array[Pattern] = round_state.legal_moves()
		var is_a: bool = (seat == LANDLORD) == a_landlord
		var play: BotPlay
		if is_a and decide_a.is_valid():
			play = decide_a.call(round_state, table, configs[seat])
		else:
			play = decide(round_state, table, configs[seat], is_a)
		var action: RoundAction = RoundAction.new(seat)
		if not play.is_pass():
			action = round_state.action_for(play.pattern)
		if (
			not SelfPlay.is_offered(play, legal)
			or round_state.apply(action) != RoundState.Reason.OK
		):
			illegal += 1
			return false
	var winner: int = round_state.winner()
	_last_winner = winner
	return winner != Seats.NONE and (winner == LANDLORD) == a_landlord


# Searches `decision` the reference way through the native extension and in GDScript and
# counts a difference; nothing for a decision with nothing to search.
func _check(decision: SearchDecision) -> void:
	if decision == null:
		return
	_check_left -= 1
	checked += 1
	var position: BotPosition = decision.position
	var results: PackedByteArray = _native.call(
		NATIVE_METHOD,
		SearchEncoding.rules(position.table),
		SearchEncoding.weights(position.config.weights),
		SearchEncoding.position(position, decision.candidates),
		SearchEncoding.hands(decision.samples)
	)
	var expected: PackedByteArray = PackedByteArray()
	for sample: int in decision.samples.size():
		for candidate: int in decision.candidates.size():
			expected.append(decision.roll(sample, candidate))
	if expected != results:
		differences += 1
		printerr("checked decision %d: native results differ from SearchReference.roll" % checked)


static func _seeded(config: BotConfig, deal_seed: int) -> BotConfig:
	var seeded: BotConfig = config.copy()
	seeded.search_seed = deal_seed
	return seeded
