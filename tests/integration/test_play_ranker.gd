extends GdUnitTestSuite
## PlayRanker against the native library: a decision ranked twice gives the same play, the
## blocking and the polled calls agree, the play is legal, and without the library a villager
## plays its tier's policy play. Needs the library built (bash tools/build_native.sh).

## Positions from a lead and from a peasant following, each with plays to choose from.
const POSITIONS: Array[Array] = [
	[["3399TJQKA8", "4578", "6KA"], []],
	[["39TJQ", "4578", "6KA"], ["3"]],
	[["3456789TJQ", "QQKKA2", "99AA5"], ["3", ""]],
]

var _table: BotTable = BotTable.new(RuleSet.default_rules(), Ranks.identity_map())


func _expert() -> BotConfig:
	return BotConfig.new(BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.EXPERT, 7)


func _liking() -> BotConfig:
	var config: BotConfig = BotConfig.new(BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.HARD, 7)
	config.liking.resize(Pattern.Type.size())
	config.liking[Pattern.Type.PAIR] = BotConfig.TABLE.liking[Personality.Level.HIGH]
	config.room = BotConfig.TABLE.room[Personality.Level.HIGH]
	return config


func _round(position: Array) -> RoundState:
	var seats: Array[String] = []
	seats.assign(position[0])
	var plays: Array[String] = []
	plays.assign(position[1])
	return BotScript.round_after(seats, plays)


func _request(round_state: RoundState, config: BotConfig) -> SearchRequest:
	var seat: int = round_state.seat_to_act()
	return SearchRequest.new(
		seat, round_state.view_for(seat), round_state.legal_moves(), _table, config
	)


func _decided_on_a_thread(request: SearchRequest) -> BotPlay:
	var relay: NativeRelay = NativeRelay.new()
	PlayRanker.relay = relay
	var found: Array[BotPlay] = []
	var thread: Thread = Thread.new()
	thread.start(
		func() -> void:
			found.append(
				PlayRanker.new().decide(request.view, request.legal, _table, request.config)
			)
	)
	while thread.is_alive():
		relay.step(PlayRanker.LIBRARY_CLASS)
	thread.wait_to_finish()
	PlayRanker.relay = null
	return found[0]


func _needs_a_ranking(request: SearchRequest) -> bool:
	var ranking: PlayRanking = PlayRanking.new(request.view, request.legal, _table, request.config)
	return ranking.decided == null and ranking.plays.size() >= 2


func after_test() -> void:
	PlayRanker.relay = null


func _offered(play: BotPlay, round_state: RoundState) -> bool:
	return SelfPlay.is_offered(play, round_state.legal_moves())


func test_the_library_is_loaded() -> void:
	(
		assert_bool(PlayRanker.new().has_library())
		. override_failure_message("Build the library with bash tools/build_native.sh")
		. is_true()
	)


func test_a_decision_ranked_twice_gives_the_same_play() -> void:
	for config: BotConfig in [_expert(), _liking()]:
		for position: Array in POSITIONS:
			var round_state: RoundState = _round(position)
			var request: SearchRequest = _request(round_state, config)
			var first: BotPlay = PlayRanker.new().decide(
				request.view, request.legal, _table, config
			)
			var again: BotPlay = PlayRanker.new().decide(
				request.view, request.legal, _table, config
			)
			assert_bool(_offered(first, round_state)).is_true()
			assert_bool(again.pattern.equals(first.pattern)).is_true()


func test_the_blocking_and_the_polled_calls_agree() -> void:
	var ranker: PlayRanker = PlayRanker.new()
	for config: BotConfig in [_expert(), _liking()]:
		for position: Array in POSITIONS:
			var request: SearchRequest = _request(_round(position), config)
			var blocking: BotPlay = ranker.decide(request.view, request.legal, _table, config)
			ranker.begin(request)
			while not ranker.is_ranked():
				pass
			var polled: BotPlay = ranker.take()
			assert_bool(polled.pattern.equals(blocking.pattern)).is_true()
			assert_int(polled.rationale).is_equal(blocking.rationale)


func test_take_waits_for_a_ranking_still_running() -> void:
	var ranker: PlayRanker = PlayRanker.new()
	var request: SearchRequest = _request(_round(POSITIONS[0]), _expert())
	var blocking: BotPlay = ranker.decide(request.view, request.legal, _table, request.config)
	ranker.begin(request)
	assert_bool(ranker.take().pattern.equals(blocking.pattern)).is_true()
	assert_bool(ranker.is_running()).is_false()
	assert_object(ranker.take()).is_null()


func test_without_the_library_a_villager_plays_its_policy() -> void:
	var missing: PlayRanker = PlayRanker.new(&"NoSuchLibrary")
	assert_bool(missing.has_library()).is_false()
	for position: Array in POSITIONS:
		var round_state: RoundState = _round(position)
		var request: SearchRequest = _request(round_state, _expert())
		var policy: BotPlay = Bot.decide_play(
			request.view, request.legal, _table, request.config, BotBudget.unlimited()
		)
		var play: BotPlay = missing.decide(request.view, request.legal, _table, request.config)
		assert_bool(play.pattern.equals(policy.pattern)).is_true()
		missing.begin(request)
		assert_bool(missing.is_ranked()).is_true()
		assert_bool(missing.take().pattern.equals(policy.pattern)).is_true()


func test_expert_alone_plays_as_hard() -> void:
	var hard: BotConfig = BotConfig.new(BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.HARD, 7)
	for position: Array in POSITIONS:
		var request: SearchRequest = _request(_round(position), _expert())
		var expert: BotPlay = Bot.decide_play(
			request.view, request.legal, _table, request.config, BotBudget.unlimited()
		)
		var policy: BotPlay = Bot.decide_play(
			request.view, request.legal, _table, hard, BotBudget.unlimited()
		)
		assert_bool(expert.pattern.equals(policy.pattern)).is_true()


func test_villagers_ranking_every_play_finish_whole_games() -> void:
	var ranker: PlayRanker = PlayRanker.new()
	var table: SeatRules = SeatRules.uniform(RuleSet.default_rules(), Ranks.identity_map())
	for deal_seed: int in 2:
		var seats: Array[BotConfig] = [_expert(), _liking(), _expert()]
		var result: SelfPlayResult = SelfPlay.play_round(
			SelfPlay.deal_from_seed(deal_seed), deal_seed, seats, table, Callable(), ranker.decide
		)
		assert_int(result.illegal_actions).is_equal(0)
		assert_int(result.winner).is_not_equal(Seats.NONE)


func test_a_decision_begun_over_an_earlier_one_is_ranked() -> void:
	var ranker: PlayRanker = PlayRanker.new()
	var requests: Array[SearchRequest] = []
	for index: int in POSITIONS.size():
		requests.append(_request(_round(POSITIONS[index]), _expert()))
		assert_bool(_needs_a_ranking(requests[index])).is_true()
	ranker.begin(requests[0])
	ranker.begin(requests[1])
	var second: BotPlay = ranker.take()
	var expected: BotPlay = PlayRanker.new().decide(
		requests[1].view, requests[1].legal, _table, requests[1].config
	)
	assert_bool(second.pattern.equals(expected.pattern)).is_true()
	assert_int(second.rationale).is_equal(expected.rationale)
	ranker.begin(requests[2])
	var third: BotPlay = ranker.take()
	expected = PlayRanker.new().decide(
		requests[2].view, requests[2].legal, _table, requests[2].config
	)
	assert_bool(third.pattern.equals(expected.pattern)).is_true()


func test_a_decision_made_on_a_worker_thread_through_the_relay_is_the_main_threads() -> void:
	for config: BotConfig in [_expert(), _liking()]:
		for position: Array in POSITIONS:
			var request: SearchRequest = _request(_round(position), config)
			var main: BotPlay = PlayRanker.new().decide(request.view, request.legal, _table, config)
			var worker: BotPlay = _decided_on_a_thread(request)
			assert_bool(worker.pattern.equals(main.pattern)).is_true()
			assert_int(worker.rationale).is_equal(main.rationale)
	assert_object(PlayRanker.relay).is_null()


func test_a_worker_thread_with_no_relay_plays_its_tiers_policy() -> void:
	var request: SearchRequest = _request(_round(POSITIONS[0]), _expert())
	assert_bool(_needs_a_ranking(request)).is_true()
	var policy: BotPlay = Bot.decide_play(
		request.view, request.legal, _table, request.config, BotBudget.unlimited()
	)
	var found: Array[BotPlay] = []
	var thread: Thread = Thread.new()
	thread.start(
		func() -> void:
			found.append(
				PlayRanker.new().decide(request.view, request.legal, _table, request.config)
			)
	)
	thread.wait_to_finish()
	assert_bool(found[0].pattern.equals(policy.pattern)).is_true()
	assert_int(found[0].rationale).is_not_equal(BotRationale.Code.SEARCHED)
