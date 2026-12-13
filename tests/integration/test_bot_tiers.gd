extends GdUnitTestSuite
## What each tier does and its strength in small samples; tools/tournament.gd measures the
## 2,000-game bar.

const CLEAR_MARGIN: float = 0.55

var _rules: RuleSet = RuleSet.default_rules()
var _map: PackedByteArray = Ranks.identity_map()
var _table: SeatRules = SeatRules.uniform(_rules, _map)


func _config(tier: BotConfig.Tier) -> BotConfig:
	return BotConfig.new(BotConfig.DEFAULT_WEIGHTS, tier)


func _rate(high: BotConfig, low: BotConfig, deals: int) -> float:
	var wins: int = 0
	for deal_seed: int in deals:
		wins += SelfPlay.play_duplicate(SelfPlay.deal_from_seed(deal_seed), high, low, _table)
	return float(wins) / (deals * 2)


func test_easy_answers_with_the_lowest_play() -> void:
	var play: BotPlay = BotScript.decide(
		["9TJQKA", "8TK2", "567"], ["9"], 0, _config(BotConfig.Tier.EASY)
	)
	assert_str(BotScript.text_of(play)).is_equal("T")


func test_easy_beats_its_own_teammate() -> void:
	var seats: Array[String] = ["3456789TJ", "4567", "589T"]
	var play: BotPlay = BotScript.decide(seats, ["3", "4"], 0, _config(BotConfig.Tier.EASY))
	assert_str(BotScript.text_of(play)).is_equal("5")


func test_easy_keeps_bombs_until_an_opponent_is_close() -> void:
	var seats: Array[String] = ["9456789TJQ", "33335", "678"]
	var easy: BotConfig = _config(BotConfig.Tier.EASY)
	assert_bool(BotScript.decide(seats, ["9"], 0, easy).is_pass()).is_true()
	var close: BotPlay = BotScript.decide(["98", "33335", "678"], ["9"], 0, easy)
	assert_str(BotScript.text_of(close)).is_equal("3333")


func test_medium_passes_on_its_teammate() -> void:
	var seats: Array[String] = ["3456789TJ", "4567", "589T"]
	var medium: BotConfig = _config(BotConfig.Tier.MEDIUM)
	assert_bool(BotScript.decide(seats, ["3", "4"], 0, medium).is_pass()).is_true()


func test_medium_has_no_seat_role() -> void:
	var seats: Array[String] = ["5789TJQKA", "3456789", "6Q99KK"]
	var play: BotPlay = BotScript.decide(seats, ["5", ""], 0, _config(BotConfig.Tier.MEDIUM))
	assert_str(BotScript.text_of(play)).is_equal("6")


func test_only_expert_takes_stronger_plays() -> void:
	assert_bool(_config(BotConfig.Tier.EASY).takes_stronger_plays()).is_false()
	assert_bool(_config(BotConfig.Tier.MEDIUM).takes_stronger_plays()).is_false()
	assert_bool(_config(BotConfig.Tier.HARD).takes_stronger_plays()).is_false()
	assert_bool(_config(BotConfig.Tier.EXPERT).takes_stronger_plays()).is_true()


func test_a_ranked_decision_keeps_to_legal_moves_and_can_pass() -> void:
	var round_state: RoundState = BotScript.round_after(["39TJ", "458", "67"], ["3"])
	var legal: Array[Pattern] = round_state.legal_moves()
	var table: BotTable = BotTable.new(_rules, _map)
	var play: BotPlay = PlayRanker.new().decide(
		round_state.view_for(1), legal, table, _config(BotConfig.Tier.EXPERT)
	)
	assert_bool(SelfPlay.is_offered(play, legal)).is_true()


func test_a_ranked_decision_is_repeatable() -> void:
	var round_state: RoundState = BotScript.round_after(["39TJQ", "4578", "6KA"], ["3"])
	var view: SeatView = round_state.view_for(1)
	var legal: Array[Pattern] = round_state.legal_moves()
	var table: BotTable = BotTable.new(_rules, _map)
	var expert: BotConfig = _config(BotConfig.Tier.EXPERT)
	var first: BotPlay = PlayRanker.new().decide(view, legal, table, expert)
	var again: BotPlay = PlayRanker.new().decide(view, legal, table, expert)
	assert_str(BotScript.text_of(again)).is_equal(BotScript.text_of(first))


func test_a_margin_out_of_reach_leaves_the_policy_play() -> void:
	var weights: BotWeights = BotConfig.DEFAULT_WEIGHTS.duplicate()
	weights.expert_margin = 2.0
	var round_state: RoundState = BotScript.round_after(["39TJQ", "4578", "6KA"], ["3"])
	var view: SeatView = round_state.view_for(1)
	var legal: Array[Pattern] = round_state.legal_moves()
	var table: BotTable = BotTable.new(_rules, _map)
	var expert: BotConfig = BotConfig.new(weights, BotConfig.Tier.EXPERT)
	var policy: BotPlay = Bot.decide_play(view, legal, table, expert, BotBudget.unlimited())
	var play: BotPlay = PlayRanker.new().decide(view, legal, table, expert)
	assert_str(BotScript.text_of(play)).is_equal(BotScript.text_of(policy))


func test_the_unseen_deal_fits_every_hand_and_keeps_the_kitty_with_the_landlord() -> void:
	var deal: DealResult = RoundScript.stacked_deal(["3456", "789", "TJQ"], "KA2")
	var round_state: RoundState = RoundState.new(deal, 0, _table)
	var view: SeatView = round_state.view_for(1)
	var config: BotConfig = _config(BotConfig.Tier.EXPERT)
	var table: BotTable = BotTable.new(_rules, _map)
	var scorer: CandidateScorer = CandidateScorer.new(view.own_counts, table, config.weights)
	var position: BotPosition = BotPosition.new(view, table, config, scorer)
	var hands: Array[PackedByteArray] = SearchReference.deal_unseen(position, 0)
	assert_int(hands[0][Ranks.KING]).is_equal(1)
	assert_int(hands[0][Ranks.ACE]).is_equal(1)
	assert_int(hands[0][Ranks.TWO]).is_equal(1)
	var size: int = 0
	for rank: int in Ranks.COUNT:
		size += hands[0][rank]
	assert_int(size).is_equal(view.public.remaining[0])


func test_medium_beats_easy_in_a_small_sample() -> void:
	var rate: float = _rate(_config(BotConfig.Tier.MEDIUM), _config(BotConfig.Tier.EASY), 40)
	assert_float(rate).is_greater(CLEAR_MARGIN)
