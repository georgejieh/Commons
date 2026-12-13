extends GdUnitTestSuite
## A reference rollout still running when its stop expires ends at once without a winner.

var _rules: RuleSet = RuleSet.default_rules()
var _map: PackedByteArray = Ranks.identity_map()


func test_a_rollout_ends_at_once_when_its_stop_has_expired() -> void:
	var hands: Array[PackedByteArray] = [
		RankText.counts("34567"), RankText.counts("A"), RankText.counts("45")
	]
	var table: BotTable = BotTable.new(_rules, _map)
	var config: BotConfig = BotConfig.new(BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.MEDIUM)
	var deck: PackedByteArray = Deck.new().rank_counts()
	var rollout: Rollout = Rollout.new(hands, 0, 0, null, Seats.NONE, 0, table, config, deck)
	# A clock that advances one microsecond per read: the budget is spent by the time the
	# rollout first checks it.
	var now: Array[int] = [0]
	var clock: Callable = func() -> int:
		now[0] += 1
		return now[0]
	var expired: BotBudget = BotBudget.new(1, clock)
	var steps: int = BotConfig.DEFAULT_WEIGHTS.search_step_limit
	assert_int(rollout.play_out(steps, expired)).is_equal(Seats.NONE)
	assert_int(rollout.play_out(steps)).is_not_equal(Seats.NONE)
