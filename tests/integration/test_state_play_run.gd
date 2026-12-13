extends GdUnitTestSuite
## Villager state in a played round: on the same seeded deals, a hungry Li bids on hands
## Li's own ambition passes and never passes a hand Li would bid on, and a watched Li passes
## hands Li would bid on and bids on none Li would pass. The round plays out with no refused
## bot action, and a save mid-Set resumes to the same configs.

const SEEDS: int = 24
## Upper bound on player turns in a round.
const STEPS: int = 400
const FAMILY: String = "li"


## A roster run with only Li and Wang, so both are seated, with Li's counts and Wang's
## Denunciation as given.
func _loop(
	seed_value: int, hunger: int, watch: int, configs: Array[BotConfig], wang_watch: int = 0
) -> RunLoop:
	var state: RunState = RunState.new(seed_value)
	Roster.start(state, RunDefaults.VILLAGE, [])
	state.roster = state.roster.filter(
		func(found: RosterEntry) -> bool: return found.family_id in [FAMILY, "wang"]
	)
	state.villager_hunger[FAMILY] = hunger
	state.villager_denunciation[FAMILY] = watch
	state.villager_denunciation["wang"] = wang_watch
	var no_modifiers: Array[ModifierDef] = []
	var loop: RunLoop = RunLoop.new(
		state, configs, SetConfig.new(), RunDefaults.PARAMS, no_modifiers
	)
	loop.start_set()
	return loop


## Returns Li's first bid of the Set's first round (1 for a call); the round is then played out.
func _first_bid(seed_value: int, hunger: int, watch: int) -> int:
	var loop: RunLoop = _loop(seed_value, hunger, watch, RunScript.bots())
	var script: RunScript = RunScript.new()
	for _step: int in STEPS:
		if loop.state.round_index > 0 or not script.act(loop):
			break
	assert_int(loop.refused_bot_actions).is_zero()
	var seat: int = loop.state.table.find(FAMILY)
	for event: RunEvent in loop.events():
		if event.type == RunEvent.Type.BID and event.seat == seat:
			return event.value
	return -1


func test_hunger_bids_where_its_own_would_not_and_the_watch_holds_back() -> void:
	var bolder: int = 0
	var shyer: int = 0
	for seed_value: int in range(1, SEEDS + 1):
		var own: int = _first_bid(seed_value, 0, 0)
		var hungry: int = _first_bid(seed_value, RunDefaults.METERS.villager_hungry, 0)
		var watched: int = _first_bid(seed_value, 0, RunDefaults.METERS.villager_watched)
		var context: String = (
			"seed %d: own %d hungry %d watched %d" % [seed_value, own, hungry, watched]
		)
		assert_int(own).override_failure_message(context).is_not_equal(-1)
		assert_bool(hungry >= own and own >= watched).override_failure_message(context).is_true()
		bolder += hungry - own
		shyer += own - watched
	assert_int(bolder).is_greater(0)
	assert_int(shyer).is_greater(0)


## Saving a round or more into a Set, with Li hungry and Wang watched, resumes to configs
## that read the same, and both runs play the Set out alike.
func test_a_mid_set_save_resumes_to_the_same_configs() -> void:
	var configs: Array[BotConfig] = RunScript.bots()
	var watched: int = RunDefaults.METERS.villager_watched
	var loop: RunLoop = _loop(3, RunDefaults.METERS.villager_hungry, 0, configs, watched)
	var script: RunScript = RunScript.new()
	while loop.state.round_index < 1 and script.act(loop):
		pass
	assert_int(loop.awaiting()).is_not_equal(RunLoop.Awaiting.SET_OVER)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(loop.record.to_dict()))
	var resumed_configs: Array[BotConfig] = RunScript.bots()
	var no_modifiers: Array[ModifierDef] = []
	var resumed: RunLoop = RunRecord.resume(
		saved, resumed_configs, SetConfig.new(), RunDefaults.PARAMS, no_modifiers
	)
	assert_object(resumed).is_not_null()
	var li: int = loop.state.table.find(FAMILY)
	assert_float(configs[li].ambition).is_equal(BotConfig.TABLE.ambition[Personality.Level.HIGH])
	for seat: int in [1, 2]:
		_assert_same(resumed_configs[seat], configs[seat], "seat %d" % seat)
	RunScript.new().play_until_set_over(loop)
	RunScript.new().play_until_set_over(resumed)
	assert_dict(resumed.state.to_dict()).is_equal(loop.state.to_dict())


func _assert_same(config: BotConfig, resumed: BotConfig, context: String) -> void:
	var values: Array[float] = [
		config.ambition,
		config.bomb_shift,
		config.cooperation,
		config.honesty,
		config.lie_share,
		config.grudge,
	]
	var expected: Array[float] = [
		resumed.ambition,
		resumed.bomb_shift,
		resumed.cooperation,
		resumed.honesty,
		resumed.lie_share,
		resumed.grudge
	]
	assert_array(values).override_failure_message(context).is_equal(expected)
	assert_int(config.tier).override_failure_message(context).is_equal(resumed.tier)
