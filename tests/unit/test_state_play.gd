extends GdUnitTestSuite
## A villager's state shows in how it plays (ADR 0049): its hunger moves its levels first,
## then its watch, by whole levels or to an end, clamped once at the scale's ends; the
## moves are data; TraitShifts sets them every round for a family with and without a shift
## of its own, the shift setting the base the state moves; a boss's seat, a mirrored
## config's ambition and a run with no roster are left as they were.

const VILLAGE: VillageBook = preload("res://data/villagers/village.tres")
const METERS: MeterTable = preload("res://data/run/meters.tres")
const LOW: Personality.Level = Personality.Level.LOW
const MID: Personality.Level = Personality.Level.MID
const HIGH: Personality.Level = Personality.Level.HIGH
## Wang: ambition and bombs Low, cooperation High, honesty High; no shift.
const PLAIN: String = "wang"
## Qin: every trait Mid but grudge; an honesty shift at Famine's high band.
const SHIFTED: String = "qin"

## Each state as [hunger, watch, ambition and bombs, cooperation], the last two the level
## reached from an own level of Low, Mid and High.
var _cases: Array[Array] = [
	[0, 0, [LOW, MID, HIGH], [LOW, MID, HIGH]],
	[METERS.villager_hungry, 0, [MID, HIGH, HIGH], [LOW, MID, HIGH]],
	[METERS.villager_starving, 0, [HIGH, HIGH, HIGH], [LOW, LOW, MID]],
	[0, METERS.villager_watched, [LOW, LOW, MID], [MID, HIGH, HIGH]],
	[0, METERS.villager_marked, [LOW, LOW, LOW], [HIGH, HIGH, HIGH]],
	[METERS.villager_hungry, METERS.villager_watched, [LOW, MID, HIGH], [MID, HIGH, HIGH]],
	[METERS.villager_starving, METERS.villager_watched, [MID, MID, MID], [LOW, MID, HIGH]],
	[METERS.villager_hungry, METERS.villager_marked, [LOW, LOW, LOW], [HIGH, HIGH, HIGH]],
	[METERS.villager_starving, METERS.villager_marked, [LOW, LOW, LOW], [HIGH, HIGH, HIGH]],
]


## A roster run with the player in seat 0, Qin in seat 1 and Wang in seat 2.
func _state() -> RunState:
	var state: RunState = RunState.new(7)
	Roster.start(state, VILLAGE, [])
	state.table.assign([RunState.DEFAULT_TABLE[0], SHIFTED, PLAIN])
	state.landlord_seat = 1
	return state


func _configs() -> Array[BotConfig]:
	var configs: Array[BotConfig] = [BotConfig.new()]
	for family_id: String in [SHIFTED, PLAIN]:
		configs.append(BotConfig.from_personality(VILLAGE.family(family_id).personality))
	return configs


func test_the_moves_are_data() -> void:
	var moves: StateMoves = VillagerStates.MOVES
	assert_dict(moves.hungry).is_equal({"honesty": -1, "ambition": 1, "bomb_aggression": 1})
	assert_dict(moves.starving).is_equal(
		{"honesty": -2, "ambition": 2, "bomb_aggression": 2, "cooperation": -1}
	)
	assert_dict(moves.watched).is_equal(
		{"honesty": 1, "ambition": -1, "bomb_aggression": -1, "cooperation": 1}
	)
	assert_dict(moves.marked).is_equal(
		{"honesty": 1, "ambition": -2, "bomb_aggression": -2, "cooperation": 2}
	)
	for band: Dictionary in [moves.hungry, moves.starving, moves.watched, moves.marked]:
		for trait_name: String in band:
			assert_bool(VillageDrift.TRAITS.has(trait_name)).is_true()


## Every state alone and with the other, from every own level: ambition and bombs up a
## level while hungry and to the highest while starving, down a level while watched and
## to the lowest while marked; cooperation down a level while starving, up while watched
## and to the highest while marked; grudge never; clamped at both ends.
func test_the_level_each_state_and_both_reach() -> void:
	for case: Array in _cases:
		var state: RunState = _state()
		state.villager_hunger[PLAIN] = case[0]
		state.villager_denunciation[PLAIN] = case[1]
		for own: Personality.Level in [LOW, MID, HIGH]:
			var where: String = "%s from %d" % [str(case), own]
			for trait_name: String in ["ambition", "bomb_aggression"]:
				var level: Personality.Level = VillagerStates.level(
					trait_name, own, state, PLAIN, METERS
				)
				assert_int(level).override_failure_message(where).is_equal(case[2][own])
			var together: Personality.Level = VillagerStates.level(
				"cooperation", own, state, PLAIN, METERS
			)
			assert_int(together).override_failure_message(where).is_equal(case[3][own])
			var grudge: Personality.Level = VillagerStates.level(
				"grudge", own, state, PLAIN, METERS
			)
			assert_int(grudge).is_equal(own)


## Honesty is worked out by the same order, as ADR 0048 built it: a Low family hungry and
## watched is clamped only once both have moved it, so it stays Low.
func test_honesty_takes_the_same_order() -> void:
	var state: RunState = _state()
	state.villager_hunger[PLAIN] = METERS.villager_hungry
	state.villager_denunciation[PLAIN] = METERS.villager_watched
	assert_int(VillagerStates.honesty(LOW, state, PLAIN, METERS)).is_equal(LOW)
	assert_int(VillagerStates.honesty(HIGH, state, PLAIN, METERS)).is_equal(HIGH)
	state.villager_hunger[PLAIN] = METERS.villager_starving
	assert_int(VillagerStates.honesty(HIGH, state, PLAIN, METERS)).is_equal(MID)


## A family with no shift, starving: its config bids and bombs at the highest and backs
## its teammate a level less; fed and unwatched again, it is back at its own.
func test_trait_shifts_move_a_family_without_a_shift() -> void:
	var state: RunState = _state()
	var configs: Array[BotConfig] = _configs()
	var table: PersonalityTable = BotConfig.TABLE
	state.villager_hunger[PLAIN] = METERS.villager_starving
	TraitShifts.apply(state, configs, VILLAGE, METERS)
	assert_float(configs[2].ambition).is_equal(table.ambition[HIGH])
	assert_float(configs[2].bomb_shift).is_equal(table.bomb_aggression[HIGH])
	assert_float(configs[2].cooperation).is_equal_approx(table.cooperation[MID], 1e-6)
	assert_float(configs[2].honesty).is_equal_approx(table.honesty[LOW], 1e-6)
	state.villager_hunger[PLAIN] = 0
	state.villager_denunciation[PLAIN] = METERS.villager_marked
	TraitShifts.apply(state, configs, VILLAGE, METERS)
	assert_float(configs[2].ambition).is_equal(table.ambition[LOW])
	assert_float(configs[2].bomb_shift).is_equal(table.bomb_aggression[LOW])
	assert_float(configs[2].cooperation).is_equal_approx(table.cooperation[HIGH], 1e-6)
	state.villager_denunciation[PLAIN] = 0
	TraitShifts.apply(state, configs, VILLAGE, METERS)
	var own: BotConfig = BotConfig.from_personality(VILLAGE.family(PLAIN).personality)
	_assert_same(configs[2], own)


## A shift sets a trait's base and the state moves it from there: Qin given an ambition
## shift to Low at Famine's high band is Mid while hungry there and High while hungry below
## it; Qin's honesty shift still takes the lower honesty.
func test_a_familys_shift_sets_the_base_its_state_moves() -> void:
	var book: VillageBook = VILLAGE.duplicate() as VillageBook
	var families: Array[FamilyDef] = []
	for family: FamilyDef in VILLAGE.families:
		families.append(family)
	var qin: FamilyDef = VILLAGE.family(SHIFTED).duplicate() as FamilyDef
	var shift: TraitShift = TraitShift.new()
	shift.meter = RunMeters.FAMINE
	shift.trait_name = "ambition"
	shift.level = LOW
	var shifts: Array[TraitShift] = qin.shifts.duplicate()
	shifts.append(shift)
	qin.shifts = shifts
	families[families.find(VILLAGE.family(SHIFTED))] = qin
	book.families = families
	var state: RunState = _state()
	var configs: Array[BotConfig] = _configs()
	var table: PersonalityTable = BotConfig.TABLE
	state.villager_hunger[SHIFTED] = METERS.villager_hungry
	state.famine = METERS.famine.high
	var shifted: Array[int] = TraitShifts.apply(state, configs, book, METERS)
	assert_float(configs[1].ambition).is_equal(table.ambition[MID])
	assert_float(configs[1].bomb_shift).is_equal(table.bomb_aggression[HIGH])
	assert_float(configs[1].honesty).is_equal_approx(table.honesty[LOW], 1e-6)
	assert_array(shifted).is_equal([1])
	state.famine = METERS.famine.high - 1
	TraitShifts.apply(state, configs, book, METERS)
	assert_float(configs[1].ambition).is_equal(table.ambition[HIGH])


## A boss's seat keeps its own play, its honesty moved as before (ADR 0048); a mirrored
## config keeps the player's ambition and type bias and its tier, its bombs moved.
func test_a_boss_and_a_mirror_keep_what_is_theirs() -> void:
	var state: RunState = _state()
	var configs: Array[BotConfig] = _configs()
	var table: PersonalityTable = BotConfig.TABLE
	state.boss_family = PLAIN
	state.villager_hunger[PLAIN] = METERS.villager_starving
	state.villager_hunger[SHIFTED] = METERS.villager_starving
	var styles: Array[PlayerStyle] = []
	PlayerStyle.mirror(configs[1], styles, RunPools.BOSSES)
	var bias: PackedFloat32Array = configs[1].type_bias.duplicate()
	var ambition: float = configs[1].ambition
	var tier: BotConfig.Tier = configs[1].tier
	TraitShifts.apply(state, configs, VILLAGE, METERS)
	var own: BotConfig = BotConfig.from_personality(VILLAGE.family(PLAIN).personality)
	assert_float(configs[2].ambition).is_equal(own.ambition)
	assert_float(configs[2].bomb_shift).is_equal(own.bomb_shift)
	assert_float(configs[2].cooperation).is_equal(own.cooperation)
	assert_float(configs[2].honesty).is_equal_approx(table.honesty[LOW], 1e-6)
	assert_bool(configs[1].mirrored).is_true()
	assert_float(configs[1].ambition).is_equal(ambition)
	assert_array(Array(configs[1].type_bias)).is_equal(Array(bias))
	assert_int(configs[1].tier).is_equal(tier)
	assert_float(configs[1].bomb_shift).is_equal(table.bomb_aggression[HIGH])
	assert_bool(configs[1].copy().mirrored).is_true()


## A run with no roster, as the arrival's with its scripted villager and the demo's, has
## nobody moved, whatever its counts say.
func test_a_run_with_no_roster_is_not_moved() -> void:
	var state: RunState = RunState.new(7)
	var configs: Array[BotConfig] = _configs()
	configs[2].scripted = ScriptedVillager.new(2)
	for family_id: String in state.table:
		state.villager_hunger[family_id] = METERS.villager_starving
		state.villager_denunciation[family_id] = METERS.villager_marked
	assert_array(TraitShifts.apply(state, configs, VILLAGE, METERS)).is_empty()
	for seat: int in [1, 2]:
		var family_id: String = [SHIFTED, PLAIN][seat - 1]
		_assert_same(
			configs[seat], BotConfig.from_personality(VILLAGE.family(family_id).personality)
		)
	assert_object(configs[2].scripted).is_not_null()


func _assert_same(config: BotConfig, own: BotConfig) -> void:
	assert_float(config.ambition).is_equal(own.ambition)
	assert_float(config.bomb_shift).is_equal(own.bomb_shift)
	assert_float(config.cooperation).is_equal(own.cooperation)
	assert_float(config.honesty).is_equal(own.honesty)
	assert_float(config.lie_share).is_equal(own.lie_share)
	assert_float(config.grudge).is_equal(own.grudge)
