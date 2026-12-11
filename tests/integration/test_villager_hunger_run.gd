extends GdUnitTestSuite
## A villager family's hunger and Denunciation through the run loop (ADR 0048): nothing
## moves a household's hunger inside a Quota; at its close each seated household's moves
## once, by whether what reached it met its own Quota, before starvation reads it; two
## caught lies send a family to reeducation at the Quota's close with its count reset, and
## the Set it comes back for names it; and both counts survive a save, from before this
## change and from the middle of a Set.

const SEEDS: int = 6


## A roster run's first Set on sets, or on a curve no Set meets.
func _loop(seed_value: int, sets: SetConfig = null) -> RunLoop:
	if sets == null:
		sets = DebuffScript.hard_sets()
	var state: RunState = RunState.new(seed_value)
	Roster.start(state, RunDefaults.VILLAGE, [])
	var none: Array[ModifierDef] = []
	var loop: RunLoop = RunLoop.new(state, RunScript.bots(), sets, RunDefaults.PARAMS, none)
	loop.start_set()
	return loop


## What reached the household in seat over the Quota's events: its landlord's banks and
## its shares.
func _take(events: Array[RunEvent], seat: int) -> float:
	var took: float = 0.0
	for event: RunEvent in events:
		if event.seat != seat:
			continue
		if event.type == RunEvent.Type.BANKED:
			took += event.amount
		elif event.type == RunEvent.Type.SHARE_PAID:
			took += event.value
	return took


## Across whole played Quotas, no household's hunger moves until the close; there each
## seated household moves once, after the last split, down by the met row when what
## reached it is at least half the curve's target for the rounds played, up by the missed
## row when under; and both have happened.
func test_hunger_moves_once_at_the_close_by_the_households_quota() -> void:
	var seen: Dictionary[String, bool] = {}
	for seed_value: int in range(1, 2 * SEEDS + 1):
		# Odd seeds on the real curve, even ones on a curve no household meets.
		var sets: SetConfig = SetConfig.new() if seed_value % 2 == 1 else DebuffScript.hard_sets()
		var loop: RunLoop = _loop(seed_value, sets)
		RunScript.new().play_until_set_over(loop)
		var events: Array[RunEvent] = loop.events()
		var last_split: int = -1
		var moves: Array[RunEvent] = []
		for index: int in events.size():
			if events[index].type == RunEvent.Type.SHARE_PAID:
				last_split = index
			elif events[index].type == RunEvent.Type.VILLAGER_HUNGER:
				assert_int(index).is_greater(last_split)
				moves.append(events[index])
		assert_int(moves.size()).is_equal(2)
		var state: RunState = loop.state
		var rounds: float = float(state.round_index) / sets.max_rounds()
		var quota: float = sets.target(state.year, state.set_type) * 0.5 * rounds
		for move: RunEvent in moves:
			assert_int(move.seat).is_not_equal(RunLoop.PLAYER)
			var met: bool = _take(events, move.seat) >= quota
			var row: String = VillagerStates.MET if met else VillagerStates.MISSED
			var most: int = RunDefaults.PARAMS.meter_max
			var now: int = clampi(RunDefaults.METERS.source(row).amount, 0, most)
			assert_int(move.value).is_equal(now)
			assert_float(move.amount).is_equal(float(now))
			assert_str(move.text).is_equal(state.table[move.seat])
			assert_int(state.villager_hunger[move.text]).is_equal(now)
			seen[row] = true
	assert_bool(seen.has(VillagerStates.MET)).is_true()
	assert_bool(seen.has(VillagerStates.MISSED)).is_true()


## Starvation reads the hunger the close has just moved: the household that held the seat
## and met its Quota falls from 20 to 0, its neighbour that was paid nothing rises to 40,
## and the neighbour starves where the hunger before the close would have taken the other.
func test_starvation_reads_the_hunger_the_close_left() -> void:
	var loop: RunLoop = _loop(4)
	var state: RunState = loop.state
	var holder: String = state.table[1]
	var neighbour: String = state.table[2]
	state.villager_hunger[holder] = 20
	state.famine = RunDefaults.METERS.famine.high
	state.round_index = SetConfig.new().max_rounds()
	var logged: SetLog = loop.set_log
	logged.add(RunEvent.new(RunEvent.Type.BANKED, 1, 0, 750.0))
	logged.add(RunEvent.new(RunEvent.Type.SHARE_PAID, 2, 0))
	var close: QuotaClose = QuotaClose.new(
		state, logged, ModifierStack.new(), RunDefaults.METERS, RunDefaults.PARAMS
	)
	close.close(SetConfig.new(), 1e9)
	assert_int(state.villager_hunger[holder]).is_equal(0)
	assert_int(state.villager_hunger[neighbour]).is_equal(40)
	assert_int(Roster.entry(state, neighbour).status).is_equal(RosterEntry.Status.DEAD)
	assert_int(Roster.entry(state, holder).status).is_equal(RosterEntry.Status.ACTIVE)


## Two caught lies mark a family: at the Quota's close it is sent away and its count
## reset; the Set after the one it misses names it as it begins.
func test_two_caught_lies_send_a_family_away_and_its_return_is_named() -> void:
	var loop: RunLoop = _loop(11)
	var state: RunState = loop.state
	var family_id: String = state.table[1]
	var events: Array[RunEvent] = []
	for _lie: int in 2:
		VillagerStates.denounce(state, 1, RunDefaults.METERS, RunDefaults.PARAMS.meter_max, events)
	assert_int(VillagerStates.watch(state, family_id, RunDefaults.METERS)).is_equal(
		VillagerStates.Watch.MARKED
	)
	RunScript.new().play_until_set_over(loop)
	assert_int(Roster.entry(state, family_id).status).is_equal(RosterEntry.Status.REEDUCATION)
	assert_int(state.villager_denunciation[family_id]).is_equal(0)
	assert_int(_roster_changes(loop, family_id, RosterEntry.Status.REEDUCATION)).is_equal(1)
	var back: bool = false
	for _set: int in RunDefaults.VILLAGE.reeducation_sets + 1:
		assert_int(RunScript.next_set(loop)).is_equal(RunLoop.Reason.OK)
		if _roster_changes(loop, family_id, RosterEntry.Status.ACTIVE) > 0:
			back = true
			assert_int(Roster.entry(state, family_id).status).is_equal(RosterEntry.Status.ACTIVE)
			break
		RunScript.new().play_until_set_over(loop)
	assert_bool(back).is_true()


func _roster_changes(loop: RunLoop, family_id: String, status: RosterEntry.Status) -> int:
	var found: int = 0
	for event: RunEvent in loop.events():
		var changed: bool = event.type == RunEvent.Type.ROSTER_CHANGED
		if changed and event.text == family_id and event.value == status:
			found += 1
	return found


## A save from before hunger loads with none, valid, and resumes.
func test_a_save_from_before_hunger_loads_with_none() -> void:
	var loop: RunLoop = _loop(5)
	var data: Dictionary = JSON.parse_string(JSON.stringify(loop.record.to_dict()))
	var checkpoint: Dictionary = data["checkpoint"]
	checkpoint.erase("villager_hunger")
	assert_bool(RunRecordCheck.is_valid(data)).is_false()
	var migrated: Dictionary = RunRecordMigrations.migrate_from_20(data)
	assert_bool(RunRecordCheck.is_valid(migrated)).is_true()
	var resumed: RunLoop = RunRecord.resume(migrated, RunScript.bots(), DebuffScript.hard_sets())
	assert_object(resumed).is_not_null()
	assert_bool(resumed.state.villager_hunger.is_empty()).is_true()
	assert_int(SaveService.SCHEMA_VERSION).is_equal(21)


## A save in the middle of a Set, a round or more played, resumes to the same counts,
## and plays on to the same close and the same hunger.
func test_a_mid_set_save_resumes_to_the_same_counts() -> void:
	var none: Array[ModifierDef] = []
	var sets: SetConfig = SetConfig.new()
	var checked: int = 0
	for seed_value: int in range(1, SEEDS + 1):
		var loop: RunLoop = _loop(seed_value, sets)
		var script: RunScript = RunScript.new()
		while loop.state.round_index < 1 and script.act(loop):
			pass
		if loop.awaiting() == RunLoop.Awaiting.SET_OVER:
			continue
		assert_bool(loop.state.villager_hunger.is_empty()).is_true()
		var saved: Dictionary = JSON.parse_string(JSON.stringify(loop.record.to_dict()))
		var resumed: RunLoop = RunRecord.resume(
			saved, RunScript.bots(), sets, RunDefaults.PARAMS, none
		)
		assert_object(resumed).is_not_null()
		assert_dict(resumed.state.villager_denunciation).is_equal(loop.state.villager_denunciation)
		RunScript.new().play_until_set_over(loop)
		RunScript.new().play_until_set_over(resumed)
		assert_bool(loop.state.villager_hunger.is_empty()).is_false()
		assert_dict(resumed.state.villager_hunger).is_equal(loop.state.villager_hunger)
		assert_dict(resumed.state.to_dict()).is_equal(loop.state.to_dict())
		checked += 1
	assert_int(checked).is_greater(2)
