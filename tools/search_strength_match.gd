class_name SearchStrengthMatch
extends RefCounted
## Plays seeded duplicate deals between side A and side B under the real round rules and
## tallies A's results. A searching seat's decisions are searched in full, every sample
## played, by one call to the native extension; every other decision goes to Bot.decide_play,
## unless `decide_a` decides for side A or `decide_b` for side B.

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
## Side B's plays by Pattern.Type, passes not counted.
var b_type_counts: PackedInt32Array = PackedInt32Array()
## The hand types whose leads by side B are counted in `b_liked_leads` and `b_liked_open`.
var b_lead_types: Array[Pattern.Type] = []
## Side B's leads.
var b_leads: int = 0
## B's leads of a type in `b_lead_types`.
var b_liked_leads: int = 0
## B's leads on which one of the plays it weighs (Bot.considered) is of a type in
## `b_lead_types`.
var b_liked_open: int = 0
## Of those, the leads on which it led a play of such a type.
var b_liked_open_taken: int = 0
## Actions the round refused, or plays not among the legal moves.
var illegal: int = 0
## A's decisions the search played out.
var searched: int = 0
## A's searched decisions whose play is not the policy's.
var overturned: int = 0
## Microseconds A's searched decisions spent in GDScript: policy play, candidates, dealing
## the samples and encoding.
var prep_usec: int = 0
## Microseconds A's searched decisions spent in the native call.
var native_usec: int = 0
## Searched decisions also played through ExpertSearch.roll.
var checked: int = 0
## Checked decisions whose native results differ from ExpertSearch.roll.
var differences: int = 0
## When valid, decides side A's plays in place of `decide`: takes the RoundState, the
## SeatRules and A's BotConfig seeded for the deal, and returns a BotPlay.
var decide_a: Callable = Callable()
## When valid, decides side B's plays in place of `decide`, taking what `decide_a` takes with
## B's BotConfig.
var decide_b: Callable = Callable()

var _native: Object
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


## `native` is the extension's NativeSearch object; the first `check` searched decisions of
## either side are also rolled in GDScript and compared.
func _init(native: Object, side_a: BotConfig, side_b: BotConfig, check: int) -> void:
	_native = native
	_side_a = side_a
	_side_b = side_b
	_check_left = check
	b_type_counts.resize(Pattern.Type.size())


## Plays the deal of `deal_seed` twice: A as landlord against two B, then B as landlord
## against two A. Each side's search seeds its sampled deals with `deal_seed`.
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


## Returns the play `config` makes for the seat to act: searched through the extension when
## the tier searches, else Bot.decide_play. Counts toward A's tallies when `is_a`.
func decide(round_state: RoundState, table: SeatRules, config: BotConfig, is_a: bool) -> BotPlay:
	var seat: int = round_state.seat_to_act()
	var legal: Array[Pattern] = round_state.legal_moves()
	var view: SeatView = round_state.view_for(seat)
	var bot_table: BotTable = BotTable.of_seat(table, seat)
	var started: int = Time.get_ticks_usec()
	var decision: SearchDecision = null
	if config.searches():
		decision = SearchDecision.of(view, legal, bot_table, config)
	if decision == null:
		return Bot.decide_play(view, legal, bot_table, config, BotBudget.unlimited())
	var position: BotPosition = decision.position
	var rules: PackedInt64Array = SearchEncoding.rules(position.table)
	var weights: PackedFloat64Array = SearchEncoding.weights(config.weights)
	var encoded: PackedInt64Array = SearchEncoding.position(position, decision.candidates)
	var hands: PackedByteArray = SearchEncoding.hands(decision.samples)
	var call_started: int = Time.get_ticks_usec()
	var results: PackedByteArray = _native.call(NATIVE_METHOD, rules, weights, encoded, hands)
	var finished: int = Time.get_ticks_usec()
	if _check_left > 0:
		_check(decision, results)
	var play: BotPlay = decision.play_for(results)
	if is_a:
		searched += 1
		prep_usec += call_started - started
		native_usec += finished - call_started
		if play != decision.fallback:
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
		elif not is_a and decide_b.is_valid():
			play = decide_b.call(round_state, table, configs[seat])
		else:
			play = decide(round_state, table, configs[seat], is_a)
		if not is_a and round_state.current_play() == null:
			_tally_b_lead(legal, play)
		var action: RoundAction = RoundAction.new(seat)
		if not play.is_pass():
			action = round_state.action_for(play.pattern)
			if not is_a:
				b_type_counts[play.pattern.type] += 1
		if (
			not SelfPlay.is_offered(play, legal)
			or round_state.apply(action) != RoundState.Reason.OK
		):
			illegal += 1
			return false
	var winner: int = round_state.winner()
	_last_winner = winner
	return winner != Seats.NONE and (winner == LANDLORD) == a_landlord


func _tally_b_lead(legal: Array[Pattern], play: BotPlay) -> void:
	b_leads += 1
	if b_lead_types.is_empty():
		return
	var liked: bool = not play.is_pass() and b_lead_types.has(play.pattern.type)
	if liked:
		b_liked_leads += 1
	var open: bool = Bot.considered(legal).any(
		func(move: Pattern) -> bool: return b_lead_types.has(move.type)
	)
	if open:
		b_liked_open += 1
		if liked:
			b_liked_open_taken += 1


func _check(decision: SearchDecision, results: PackedByteArray) -> void:
	_check_left -= 1
	checked += 1
	var expected: PackedByteArray = PackedByteArray()
	for sample: int in decision.samples.size():
		for candidate: int in decision.candidates.size():
			expected.append(decision.roll(sample, candidate))
	if expected != results:
		differences += 1
		printerr("searched decision %d: native results differ from ExpertSearch.roll" % checked)


static func _seeded(config: BotConfig, deal_seed: int) -> BotConfig:
	var seeded: BotConfig = config.copy()
	seeded.search_seed = deal_seed
	return seeded
