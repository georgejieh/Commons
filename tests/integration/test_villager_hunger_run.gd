extends GdUnitTestSuite
## A villager family's hunger and Denunciation through the run loop (ADR 0048): every
## played split moves each seated villager by what it was paid against its fair share and
## a winning villager landlord as fed; two caught lies send a family to reeducation at the
## Quota's close with its count reset, and the Set it comes back for names it; and both
## counts survive a save, from before this change and from the middle of a Set.

const SEEDS: int = 6


## A roster run's first Set, every round played: a curve no Set meets.
func _loop(seed_value: int) -> RunLoop:
	var state: RunState = RunState.new(seed_value)
	Roster.start(state, RunDefaults.VILLAGE, [])
	var none: Array[ModifierDef] = []
	var loop: RunLoop = RunLoop.new(
		state, RunScript.bots(), DebuffScript.hard_sets(), RunDefaults.PARAMS, none
	)
	loop.start_set()
	return loop


## The row a seated villager's hunger took at a round's split, worked out from what the
## round paid, or "" for a seat the split leaves alone.
func _row(at: RoundRead, seat: int) -> String:
	if seat == RunLoop.PLAYER:
		return ""
	if seat == at.landlord:
		return VillagerStates.FED if at.winner == at.landlord else ""
	var pool: int = 0
	var claimants: Array[int] = []
	for found: int in Seats.COUNT:
		if found != at.landlord:
			pool += Banking.to_pool_units(at.banked[found])
			claimants.append(found)
	var needs: PackedInt64Array = PackedInt64Array([0, 0])
	needs.fill(RunDefaults.PARAMS.base_need)
	var fair: int = Banking.split(pool, needs)[claimants.find(seat)]
	if at.shares[seat] <= 0:
		return VillagerStates.UNPAID
	return VillagerStates.SHORT if at.shares[seat] < fair else VillagerStates.FED


func test_each_split_moves_the_seated_villagers_by_the_rows() -> void:
	var seen: Dictionary[String, bool] = {}
	var most: int = RunDefaults.PARAMS.meter_max
	for seed_value: int in range(1, SEEDS + 1):
		var loop: RunLoop = _loop(seed_value)
		var hunger: Dictionary[String, int] = {}
		RunScript.new().play_until_set_over(loop)
		for at: RoundRead in RoundRead.read(loop.events()):
			var moved: Dictionary[int, RunEvent] = {}
			for event: RunEvent in at.of(RunEvent.Type.VILLAGER_HUNGER):
				moved[event.seat] = event
			for seat: int in Seats.COUNT:
				var row: String = _row(at, seat)
				if row.is_empty():
					assert_bool(moved.has(seat)).is_false()
					continue
				var family_id: String = loop.state.table[seat]
				var was: int = hunger.get(family_id, 0)
				var now: int = clampi(was + RunDefaults.METERS.source(row).amount, 0, most)
				assert_int(moved[seat].value).is_equal(now - was)
				assert_float(moved[seat].amount).is_equal(float(now))
				hunger[family_id] = now
				seen[row] = true
		assert_dict(loop.state.villager_hunger).is_equal(hunger)
	assert_bool(seen.has(VillagerStates.FED)).is_true()
	assert_bool(seen.has(VillagerStates.SHORT)).is_true()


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


## A save in the middle of a Set, once a villager's hunger has moved, resumes to the same
## hunger and Denunciation, and plays on to the same end.
func test_a_mid_set_save_resumes_to_the_same_counts() -> void:
	var none: Array[ModifierDef] = []
	var checked: int = 0
	for seed_value: int in range(1, SEEDS + 1):
		var loop: RunLoop = _loop(seed_value)
		var script: RunScript = RunScript.new()
		while loop.state.villager_hunger.is_empty() and script.act(loop):
			pass
		if loop.awaiting() == RunLoop.Awaiting.SET_OVER:
			continue
		var saved: Dictionary = JSON.parse_string(JSON.stringify(loop.record.to_dict()))
		var resumed: RunLoop = RunRecord.resume(
			saved, RunScript.bots(), DebuffScript.hard_sets(), RunDefaults.PARAMS, none
		)
		assert_object(resumed).is_not_null()
		assert_dict(resumed.state.villager_hunger).is_equal(loop.state.villager_hunger)
		assert_dict(resumed.state.villager_denunciation).is_equal(loop.state.villager_denunciation)
		RunScript.new().play_until_set_over(loop)
		RunScript.new().play_until_set_over(resumed)
		assert_dict(resumed.state.to_dict()).is_equal(loop.state.to_dict())
		checked += 1
	assert_int(checked).is_greater(2)
