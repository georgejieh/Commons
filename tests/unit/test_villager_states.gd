extends GdUnitTestSuite
## A villager family's own hunger and Denunciation (ADR 0048): the split moves a seated
## villager's hunger by what it was paid against its fair share, a winning villager
## landlord is fed, both counts stay between none and the most, each has two bands, and
## the bands move the honesty the family claims at, with Qin's own shift taking the lower.

const VILLAGE: VillageBook = preload("res://data/villagers/village.tres")
const METERS: MeterTable = preload("res://data/run/meters.tres")
const POOL: int = 1000
## The player's claim when it lies: far above the true need.
const LIE: int = 90
## The villager in seat 2, honest in every claim it makes.
const VILLAGER: String = "wang"
## The landlord in seat 1.
const LANDLORD: String = "zhao"


## A roster run with the player in seat 0, the landlord in seat 1 and Wang in seat 2.
func _state() -> RunState:
	var state: RunState = RunState.new(7)
	Roster.start(state, VILLAGE, [])
	state.table.assign([RunState.DEFAULT_TABLE[0], LANDLORD, VILLAGER])
	state.landlord_seat = 1
	state.commons_pool = POOL
	return state


## Splits state's pool with the player claiming need and Wang honest, every claim audited
## when audited, and moves the villagers' hunger as the settlement does.
func _split(state: RunState, need: int, audited: bool, landlord_won: bool = false) -> void:
	var configs: Array[BotConfig] = RunScript.bots()
	configs[2].honesty = 1.0
	var events: Array[RunEvent] = []
	var faces: int = RunPools.AUDIT.die_sides if audited else 0
	var pool: int = state.commons_pool
	RoundBanking.split(state, 0, need, configs, RunDefaults.PARAMS, events, faces)
	var most: int = RunDefaults.PARAMS.meter_max
	var fair: int = RunDefaults.PARAMS.base_need
	VillagerStates.after_split(state, 0, events, 0, pool, fair, landlord_won, METERS, most)


func _row(id: String) -> int:
	return METERS.source(id).amount


func test_the_rows_and_bands_are_data() -> void:
	assert_int(_row(VillagerStates.CAUGHT_LIE)).is_equal(25)
	assert_int(_row(VillagerStates.FED)).is_equal(-10)
	assert_int(_row(VillagerStates.SHORT)).is_equal(15)
	assert_int(_row(VillagerStates.UNPAID)).is_equal(25)
	assert_int(METERS.villager_watched).is_equal(25)
	assert_int(METERS.villager_marked).is_equal(METERS.denunciation.mid)
	assert_int(METERS.villager_hungry).is_equal(40)
	assert_int(METERS.villager_starving).is_equal(70)
	# The player's own caught-lie row is the player's alone.
	assert_int(_row(RunMeters.CAUGHT_LIE)).is_equal(3)


func test_a_fair_share_feeds_the_villager() -> void:
	var state: RunState = _state()
	state.villager_hunger[VILLAGER] = 30
	_split(state, RunDefaults.PARAMS.base_need, false)
	assert_int(state.villager_hunger[VILLAGER]).is_equal(30 + _row(VillagerStates.FED))


func test_a_share_under_the_fair_one_leaves_the_villager_short() -> void:
	var state: RunState = _state()
	_split(state, LIE, false)
	assert_int(state.villager_hunger[VILLAGER]).is_equal(_row(VillagerStates.SHORT))


## The player caught: Wang is paid the whole pool, more than its fair half, so it is fed.
func test_the_villager_paid_more_than_its_fair_share_is_fed() -> void:
	var state: RunState = _state()
	state.villager_hunger[VILLAGER] = 5
	_split(state, LIE, true)
	assert_int(state.villager_hunger[VILLAGER]).is_equal(0)


func test_a_caught_villager_is_paid_nothing_and_goes_hungrier() -> void:
	var state: RunState = _state()
	var configs: Array[BotConfig] = RunScript.bots()
	configs[2].honesty = 0.0
	var events: Array[RunEvent] = []
	var caught: Array[int] = []
	var sides: int = RunPools.AUDIT.die_sides
	var fair: int = RunDefaults.PARAMS.base_need
	RoundBanking.split(state, 0, fair, configs, RunDefaults.PARAMS, events, sides, caught)
	assert_array(caught).contains_exactly([2])
	var most: int = RunDefaults.PARAMS.meter_max
	VillagerStates.after_split(state, 0, events, 0, POOL, fair, false, METERS, most)
	assert_int(state.villager_hunger[VILLAGER]).is_equal(_row(VillagerStates.UNPAID))


## Every claim caught, or nothing in the pool: nobody is paid, and the villager goes hungrier.
func test_a_lost_or_empty_pool_leaves_the_villager_unpaid() -> void:
	var lost: RunState = _state()
	var configs: Array[BotConfig] = RunScript.bots()
	configs[2].honesty = 0.0
	var events: Array[RunEvent] = []
	var sides: int = RunPools.AUDIT.die_sides
	RoundBanking.split(lost, 0, LIE, configs, RunDefaults.PARAMS, events, sides)
	var most: int = RunDefaults.PARAMS.meter_max
	var fair: int = RunDefaults.PARAMS.base_need
	VillagerStates.after_split(lost, 0, events, 0, POOL, fair, false, METERS, most)
	assert_int(lost.villager_hunger[VILLAGER]).is_equal(_row(VillagerStates.UNPAID))
	var empty: RunState = _state()
	empty.commons_pool = 0
	_split(empty, fair, false)
	assert_int(empty.villager_hunger[VILLAGER]).is_equal(_row(VillagerStates.UNPAID))


func test_a_villager_landlord_is_fed_when_it_wins_and_not_moved_when_it_loses() -> void:
	var won: RunState = _state()
	won.villager_hunger[LANDLORD] = 50
	_split(won, RunDefaults.PARAMS.base_need, false, true)
	assert_int(won.villager_hunger[LANDLORD]).is_equal(50 + _row(VillagerStates.FED))
	var lost: RunState = _state()
	lost.villager_hunger[LANDLORD] = 50
	_split(lost, RunDefaults.PARAMS.base_need, false, false)
	assert_int(lost.villager_hunger[LANDLORD]).is_equal(50)


## The player's seat and every family not seated keep what they had; a run with no roster
## moves nobody.
func test_only_seated_villagers_are_moved() -> void:
	var state: RunState = _state()
	state.villager_hunger["li"] = 45
	_split(state, LIE, false)
	assert_int(state.villager_hunger["li"]).is_equal(45)
	assert_bool(state.villager_hunger.has(RunState.DEFAULT_TABLE[0])).is_false()
	var bare: RunState = _state()
	bare.roster.clear()
	_split(bare, LIE, false)
	assert_bool(bare.villager_hunger.is_empty()).is_true()


func test_hunger_stays_between_none_and_the_most() -> void:
	var fed: RunState = _state()
	_split(fed, RunDefaults.PARAMS.base_need, false)
	assert_int(fed.villager_hunger[VILLAGER]).is_equal(0)
	var most: int = RunDefaults.PARAMS.meter_max
	var starved: RunState = _state()
	starved.villager_hunger[VILLAGER] = most - 1
	_split(starved, LIE, false)
	assert_int(starved.villager_hunger[VILLAGER]).is_equal(most)


## Each move is logged with the change, the hunger reached and the family.
func test_each_move_is_logged() -> void:
	var state: RunState = _state()
	state.villager_hunger[VILLAGER] = 4
	var events: Array[RunEvent] = []
	RoundBanking.split(state, 0, 10, RunScript.bots(), RunDefaults.PARAMS, events)
	var most: int = RunDefaults.PARAMS.meter_max
	VillagerStates.after_split(state, 0, events, 0, POOL, 10, true, METERS, most)
	var moves: Array[RunEvent] = events.filter(
		func(event: RunEvent) -> bool: return event.type == RunEvent.Type.VILLAGER_HUNGER
	)
	assert_int(moves.size()).is_equal(2)
	for event: RunEvent in moves:
		assert_str(event.text).is_equal(state.table[event.seat])
		assert_float(event.amount).is_equal(float(state.villager_hunger[event.text]))
	assert_int(moves[0].value).is_equal(-4)


func test_the_two_bands_of_each_count() -> void:
	var state: RunState = _state()
	var cases: Array[Array] = [
		[METERS.villager_hungry - 1, VillagerStates.Hunger.NONE],
		[METERS.villager_hungry, VillagerStates.Hunger.HUNGRY],
		[METERS.villager_starving - 1, VillagerStates.Hunger.HUNGRY],
		[METERS.villager_starving, VillagerStates.Hunger.STARVING],
	]
	for case: Array in cases:
		state.villager_hunger[VILLAGER] = case[0]
		assert_int(VillagerStates.hunger(state, VILLAGER, METERS)).is_equal(case[1])
	assert_int(VillagerStates.hunger(state, "li", METERS)).is_equal(VillagerStates.Hunger.NONE)
	var watches: Array[Array] = [
		[METERS.villager_watched - 1, VillagerStates.Watch.NONE],
		[METERS.villager_watched, VillagerStates.Watch.WATCHED],
		[METERS.villager_marked - 1, VillagerStates.Watch.WATCHED],
		[METERS.villager_marked, VillagerStates.Watch.MARKED],
	]
	for case: Array in watches:
		state.villager_denunciation[VILLAGER] = case[0]
		assert_int(VillagerStates.watch(state, VILLAGER, METERS)).is_equal(case[1])


## One caught lie watches a family; a second marks it.
func test_the_villagers_own_caught_lie_row_watches_then_marks() -> void:
	var state: RunState = _state()
	var events: Array[RunEvent] = []
	var most: int = RunDefaults.PARAMS.meter_max
	VillagerStates.denounce(state, 2, METERS, most, events)
	assert_int(VillagerStates.watch(state, VILLAGER, METERS)).is_equal(VillagerStates.Watch.WATCHED)
	VillagerStates.denounce(state, 2, METERS, most, events)
	assert_int(VillagerStates.watch(state, VILLAGER, METERS)).is_equal(VillagerStates.Watch.MARKED)
	assert_int(events.size()).is_equal(2)
	assert_int(events[1].type).is_equal(RunEvent.Type.VILLAGER_DENOUNCED)
	assert_int(events[1].value).is_equal(_row(VillagerStates.CAUGHT_LIE))
	assert_float(events[1].amount).is_equal(float(2 * _row(VillagerStates.CAUGHT_LIE)))
	for _lie: int in 3:
		VillagerStates.denounce(state, 2, METERS, most, events)
	assert_int(state.villager_denunciation[VILLAGER]).is_equal(most)


## Hungry lowers a level, starving is the lowest, watched raises a level after hunger.
func test_the_honesty_each_state_claims_at() -> void:
	var low: Personality.Level = Personality.Level.LOW
	var mid: Personality.Level = Personality.Level.MID
	var high: Personality.Level = Personality.Level.HIGH
	var cases: Array[Array] = [
		[0, 0, high, high],
		[METERS.villager_hungry, 0, high, mid],
		[METERS.villager_hungry, 0, low, low],
		[METERS.villager_starving, 0, high, low],
		[0, METERS.villager_watched, mid, high],
		[0, METERS.villager_marked, high, high],
		[METERS.villager_hungry, METERS.villager_watched, high, high],
		[METERS.villager_starving, METERS.villager_watched, high, mid],
		[METERS.villager_starving, METERS.villager_marked, mid, mid],
	]
	for case: Array in cases:
		var state: RunState = _state()
		state.villager_hunger[VILLAGER] = case[0]
		state.villager_denunciation[VILLAGER] = case[1]
		var own: Personality.Level = case[2]
		var level: Personality.Level = VillagerStates.honesty(own, state, VILLAGER, METERS)
		assert_int(level).override_failure_message(str(case)).is_equal(case[3])


## The claim reads the counts through TraitShifts, as Qin's shift is read: Wang, with no
## shift, claims at the level its hunger and watch give; Qin takes the lower of that and
## its Famine shift.
func test_trait_shifts_set_the_honesty_alone_and_with_qins_shift() -> void:
	var state: RunState = _state()
	state.table.assign([RunState.DEFAULT_TABLE[0], "qin", VILLAGER])
	var configs: Array[BotConfig] = [BotConfig.new()]
	for family_id: String in ["qin", VILLAGER]:
		configs.append(BotConfig.from_personality(VILLAGE.family(family_id).personality))
	var table: PersonalityTable = BotConfig.TABLE
	state.villager_hunger[VILLAGER] = METERS.villager_starving
	TraitShifts.apply(state, configs, VILLAGE, METERS)
	assert_float(configs[2].honesty).is_equal_approx(table.honesty[Personality.Level.LOW], 1e-6)
	assert_float(configs[2].lie_share).is_equal_approx(table.lie_share[Personality.Level.LOW], 1e-6)
	# Fed again, Wang is back at its own.
	state.villager_hunger[VILLAGER] = 0
	TraitShifts.apply(state, configs, VILLAGE, METERS)
	assert_float(configs[2].honesty).is_equal_approx(table.honesty[Personality.Level.HIGH], 1e-6)
	# Qin, Mid of its own, watched: High below the Famine band, Low at it (the lower).
	state.villager_denunciation["qin"] = METERS.villager_watched
	TraitShifts.apply(state, configs, VILLAGE, METERS)
	assert_float(configs[1].honesty).is_equal_approx(table.honesty[Personality.Level.HIGH], 1e-6)
	state.famine = METERS.famine.high
	var shifted: Array[int] = TraitShifts.apply(state, configs, VILLAGE, METERS)
	assert_float(configs[1].honesty).is_equal_approx(table.honesty[Personality.Level.LOW], 1e-6)
	assert_array(shifted).is_equal([1])
	# Hungry and under its Famine shift, Qin is Low either way.
	state.villager_denunciation["qin"] = 0
	state.villager_hunger["qin"] = METERS.villager_hungry
	TraitShifts.apply(state, configs, VILLAGE, METERS)
	assert_float(configs[1].honesty).is_equal_approx(table.honesty[Personality.Level.LOW], 1e-6)


## Starvation takes the hungriest seated family; on a tie the one fed least, then the later.
func test_starvation_takes_the_hungriest() -> void:
	var state: RunState = _state()
	state.table.assign([RunState.DEFAULT_TABLE[0], "li", "chen"])
	state.famine = METERS.famine.high
	var summary: SetSummary = SetSummary.new(0)
	summary.add("chen", SetSummary.Kind.FED, 3)
	state.summaries.append(summary)
	state.villager_hunger["chen"] = METERS.villager_starving
	state.villager_hunger["li"] = METERS.villager_hungry
	var per_year: int = VILLAGE.starvations_per_year
	assert_str(VillageFates.starve(state, METERS.famine, per_year, SetLog.new())).is_equal("chen")
	var tied: RunState = _state()
	tied.table.assign([RunState.DEFAULT_TABLE[0], "li", "chen"])
	tied.famine = METERS.famine.high
	tied.summaries.append(summary)
	tied.villager_hunger["chen"] = 50
	tied.villager_hunger["li"] = 50
	assert_str(VillageFates.starve(tied, METERS.famine, per_year, SetLog.new())).is_equal("li")
