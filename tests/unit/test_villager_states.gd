extends GdUnitTestSuite
## A villager family's own hunger and Denunciation (ADR 0048): a household's own Quota is
## a share of the curve's target with no norm, file or boss on it, for the rounds the
## Quota ran; what reached it is what it banked as landlord and was paid at the splits;
## at the close its hunger falls when it met that Quota and rises when it missed, the
## player, a boss and a run with no roster left alone; both counts stay between none and
## the most, each has two bands, and the bands move the honesty the family claims at, with
## Qin's own shift taking the lower.

const VILLAGE: VillageBook = preload("res://data/villagers/village.tres")
const METERS: MeterTable = preload("res://data/run/meters.tres")
const POOL: int = 1000
## The villager in seat 2, honest in every claim it makes.
const VILLAGER: String = "wang"
## The landlord in seat 1.
const LANDLORD: String = "zhao"
## The first small Quota's own target on the curve, and its rounds.
const TARGET: float = 1500.0
const ROUNDS: int = 4


## A roster run with the player in seat 0, the landlord in seat 1 and Wang in seat 2, in
## the first small Quota after all its rounds.
func _state() -> RunState:
	var state: RunState = RunState.new(7)
	Roster.start(state, VILLAGE, [])
	state.table.assign([RunState.DEFAULT_TABLE[0], LANDLORD, VILLAGER])
	state.landlord_seat = 1
	state.commons_pool = POOL
	state.year = 1
	state.set_type = RunState.SetType.SMALL
	state.round_index = ROUNDS
	return state


func _row(id: String) -> int:
	return METERS.source(id).amount


## The events of a Quota in which the landlord banked banked and Wang was paid paid.
func _quota(banked: float, paid: int) -> Array[RunEvent]:
	var events: Array[RunEvent] = []
	events.append(RunEvent.new(RunEvent.Type.BANKED, 1, 0, banked))
	events.append(RunEvent.new(RunEvent.Type.SHARE_PAID, 0, 300))
	events.append(RunEvent.new(RunEvent.Type.SHARE_PAID, 2, paid))
	return events


func _close(state: RunState, events: Array[RunEvent]) -> void:
	var most: int = RunDefaults.PARAMS.meter_max
	VillagerStates.close_quota(state, 0, SetConfig.new(), events, METERS, most)


func test_the_rows_and_bands_are_data() -> void:
	assert_int(_row(VillagerStates.CAUGHT_LIE)).is_equal(25)
	assert_int(_row(VillagerStates.MET)).is_equal(-20)
	assert_int(_row(VillagerStates.MISSED)).is_equal(40)
	assert_int(METERS.villager_quota_percent).is_equal(50)
	assert_int(METERS.villager_watched).is_equal(25)
	assert_int(METERS.villager_marked).is_equal(METERS.denunciation.mid)
	assert_int(METERS.villager_hungry).is_equal(40)
	assert_int(METERS.villager_starving).is_equal(70)
	# The player's own caught-lie row is the player's alone.
	assert_int(_row(RunMeters.CAUGHT_LIE)).is_equal(3)


## Half the curve's target, for the rounds the Quota ran of the most it may.
func test_a_households_quota_is_half_the_curves_target_for_the_rounds_run() -> void:
	var sets: SetConfig = SetConfig.new()
	assert_float(sets.target(1, RunState.SetType.SMALL)).is_equal(TARGET)
	assert_int(sets.max_rounds()).is_equal(ROUNDS)
	var small: RunState.SetType = RunState.SetType.SMALL
	assert_float(VillagerStates.household_quota(sets, 1, small, 4, 50)).is_equal(750.0)
	assert_float(VillagerStates.household_quota(sets, 1, small, 2, 50)).is_equal(375.0)
	assert_float(VillagerStates.household_quota(sets, 1, small, 1, 50)).is_equal(187.5)
	var boss: float = sets.target(2, RunState.SetType.BOSS)
	var asked: float = VillagerStates.household_quota(sets, 2, RunState.SetType.BOSS, 3, 40)
	assert_float(asked).is_equal_approx(boss * 0.4 * 3.0 / 4.0, 1e-6)


## What the landlord banked and the shares a villager was paid are its take; the player's
## seat is left out, and a caught claim's nothing adds nothing.
func test_the_take_counts_the_landlords_bank_and_the_peasants_shares() -> void:
	var events: Array[RunEvent] = _quota(400.5, 120)
	events.append(RunEvent.new(RunEvent.Type.BANKED, 2, 0, 80.0))
	events.append(RunEvent.new(RunEvent.Type.SHARE_PAID, 2, 0))
	events.append(RunEvent.new(RunEvent.Type.BANKED, 0, 0, 999.0))
	events.append(RunEvent.new(RunEvent.Type.ROUND_SCORED, 2, 0, 5000.0))
	var table: Array[String] = [RunState.DEFAULT_TABLE[0], LANDLORD, VILLAGER]
	var took: Dictionary[String, float] = VillagerStates.takes(events, table, 0)
	assert_float(took[LANDLORD]).is_equal(400.5)
	assert_float(took[VILLAGER]).is_equal(200.0)
	assert_bool(took.has(RunState.DEFAULT_TABLE[0])).is_false()


## At or over its own Quota a household's hunger falls by the met row; under it, it rises
## by the missed row; each family once, logged with the change and the hunger reached.
func test_a_met_quota_lowers_hunger_and_a_missed_one_raises_it() -> void:
	var state: RunState = _state()
	state.villager_hunger[LANDLORD] = 60
	state.villager_hunger[VILLAGER] = 10
	var events: Array[RunEvent] = _quota(750.0, 749)
	_close(state, events)
	assert_int(state.villager_hunger[LANDLORD]).is_equal(60 + _row(VillagerStates.MET))
	assert_int(state.villager_hunger[VILLAGER]).is_equal(10 + _row(VillagerStates.MISSED))
	var moves: Array[RunEvent] = _moves(events)
	assert_int(moves.size()).is_equal(2)
	assert_int(moves[0].seat).is_equal(1)
	assert_int(moves[0].value).is_equal(_row(VillagerStates.MET))
	assert_float(moves[0].amount).is_equal(40.0)
	assert_str(moves[0].text).is_equal(LANDLORD)
	assert_int(moves[1].value).is_equal(_row(VillagerStates.MISSED))
	assert_float(moves[1].amount).is_equal(50.0)


## A caught claim is paid nothing, so a household caught at every split takes nothing
## from the Commons and misses its Quota.
func test_a_household_caught_every_split_misses_its_quota() -> void:
	var state: RunState = _state()
	var configs: Array[BotConfig] = RunScript.bots()
	configs[2].honesty = 0.0
	var events: Array[RunEvent] = []
	var caught: Array[int] = []
	var sides: int = RunPools.AUDIT.die_sides
	var fair: int = RunDefaults.PARAMS.base_need
	RoundBanking.split(state, 0, fair, configs, RunDefaults.PARAMS, events, sides, caught)
	assert_array(caught).contains_exactly([2])
	assert_float(VillagerStates.takes(events, state.table, 0).get(VILLAGER, 0.0)).is_equal(0.0)
	_close(state, events)
	assert_int(state.villager_hunger[VILLAGER]).is_equal(_row(VillagerStates.MISSED))


## The household's Quota is the curve's: a norm raised by overfulfilment, the family's
## file and a False Report move the player's target and not the household's.
func test_the_households_quota_has_no_norm_or_file_on_it() -> void:
	var state: RunState = _state()
	state.norm_steps = 3
	state.identity.file_entries = 4
	state.books.norm_in_force = 20
	var raised: float = RunBooks.raised_target(SetConfig.new().normed(TARGET, 3), state)
	assert_float(raised).is_greater(TARGET)
	_close(state, _quota(750.0, 750))
	assert_int(state.villager_hunger[LANDLORD]).is_equal(0)
	assert_int(state.villager_hunger[VILLAGER]).is_equal(0)


## A Quota closed in two rounds of four asks half as much of a household.
func test_a_quick_quota_asks_less() -> void:
	var quick: RunState = _state()
	quick.round_index = 2
	_close(quick, _quota(375.0, 374))
	assert_int(quick.villager_hunger[LANDLORD]).is_equal(0)
	assert_int(quick.villager_hunger[VILLAGER]).is_equal(_row(VillagerStates.MISSED))


## The player's seat, a boss's seat and every family not seated keep what they had; a run
## with no roster moves nobody.
func test_only_seated_villagers_that_are_not_a_boss_are_moved() -> void:
	var state: RunState = _state()
	state.villager_hunger["li"] = 45
	state.boss_family = LANDLORD
	state.villager_hunger[LANDLORD] = 20
	var events: Array[RunEvent] = _quota(0.0, 0)
	_close(state, events)
	assert_int(state.villager_hunger["li"]).is_equal(45)
	assert_int(state.villager_hunger[LANDLORD]).is_equal(20)
	assert_bool(state.villager_hunger.has(RunState.DEFAULT_TABLE[0])).is_false()
	assert_int(_moves(events).size()).is_equal(1)
	var bare: RunState = _state()
	bare.roster.clear()
	var none: Array[RunEvent] = _quota(0.0, 0)
	_close(bare, none)
	assert_bool(bare.villager_hunger.is_empty()).is_true()
	assert_int(_moves(none).size()).is_equal(0)


func test_hunger_stays_between_none_and_the_most() -> void:
	var fed: RunState = _state()
	var events: Array[RunEvent] = _quota(TARGET, POOL)
	_close(fed, events)
	assert_int(fed.villager_hunger[VILLAGER]).is_equal(0)
	assert_int(_moves(events)[1].value).is_equal(0)
	var most: int = RunDefaults.PARAMS.meter_max
	var starved: RunState = _state()
	starved.villager_hunger[VILLAGER] = most - 1
	_close(starved, _quota(0.0, 0))
	assert_int(starved.villager_hunger[VILLAGER]).is_equal(most)


## One missed Quota marks a household hungry and a second running starving (0, 40, 80);
## met Quotas bring it down by 20 each, so from 80 the first leaves it hungry at 60, the
## second still hungry at 40, and the third at 20 no longer hungry.
func test_the_bands_over_consecutive_quotas() -> void:
	var state: RunState = _state()
	var bands: Array[VillagerStates.Hunger] = []
	for met: bool in [false, false, true, true, true, false]:
		_close(state, _quota(0.0, 750 if met else 0))
		bands.append(VillagerStates.hunger(state, VILLAGER, METERS))
	var none: VillagerStates.Hunger = VillagerStates.Hunger.NONE
	var hungry: VillagerStates.Hunger = VillagerStates.Hunger.HUNGRY
	var starving: VillagerStates.Hunger = VillagerStates.Hunger.STARVING
	assert_array(bands).is_equal([hungry, starving, hungry, hungry, none, hungry])


func _moves(events: Array[RunEvent]) -> Array[RunEvent]:
	return events.filter(
		func(event: RunEvent) -> bool: return event.type == RunEvent.Type.VILLAGER_HUNGER
	)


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
