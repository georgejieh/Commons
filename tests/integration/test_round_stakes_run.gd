extends GdUnitTestSuite
## Played rounds pay their stakes: every round's banked totals are its plays' scores under
## the round's multipliers with the losers' share moved to the winners; the move is logged
## once; the player's progress and the Commons follow from those totals as a peasant and as
## landlord, won or lost; and a save made after a paid round resumes to the same run.

const SEEDS: int = 12


## A first Set with no debuff and no Cadre, so only the round's own rules move a total.
func _loop(seed_value: int) -> RunLoop:
	var no_modifiers: Array[ModifierDef] = []
	var loop: RunLoop = RunLoop.new(
		RunState.new(seed_value),
		RunScript.bots(),
		SetConfig.new(),
		RunDefaults.PARAMS,
		no_modifiers
	)
	loop.start_set()
	return loop


## Every round's banked totals, its one logged move and the player's progress match the
## arithmetic, in all four of the player's cases.
func test_each_round_banks_its_totals_after_the_losers_pay() -> void:
	var seen: Dictionary[String, bool] = {}
	for seed_value: int in range(1, SEEDS + 1):
		var loop: RunLoop = _loop(seed_value)
		RunScript.new().play_until_set_over(loop)
		var progress: float = 0.0
		for round_read: RoundRead in RoundRead.read(loop.events()):
			if round_read.winner == Seats.NONE:
				continue
			var expected: PackedFloat64Array = RoundTotals.totals(
				round_read.scores,
				round_read.landlord,
				round_read.winner,
				round_read.finish,
				RuleSet.default_rules()
			)
			var moved: float = RoundTotals.stakes(expected, round_read.landlord, round_read.winner)
			var stakes: Array[RunEvent] = round_read.of(RunEvent.Type.STAKES_PAID)
			for seat: int in Seats.COUNT:
				assert_float(round_read.banked[seat]).is_equal_approx(expected[seat], 1e-6)
			assert_int(stakes.size()).is_equal(1 if moved > 0.0 else 0)
			if moved > 0.0:
				assert_float(stakes[0].amount).is_equal(moved)
				assert_int(stakes[0].seat).is_equal(round_read.landlord)
				assert_int(stakes[0].value).is_equal(
					1 if round_read.winner == round_read.landlord else 0
				)
			var as_landlord: bool = round_read.landlord == RunLoop.PLAYER
			if as_landlord:
				progress += round_read.banked[RunLoop.PLAYER]
			else:
				progress += round_read.shares[RunLoop.PLAYER]
				_check_pool(round_read)
			var side: String = "landlord" if as_landlord else "peasant"
			seen["%s %s" % [side, round_read.player_won(RunLoop.PLAYER)]] = true
		assert_float(loop.state.set_progress).is_equal_approx(progress, 1e-6)
	assert_array(seen.keys()).contains_exactly_in_any_order(
		["landlord true", "landlord false", "peasant true", "peasant false"]
	)


## The peasants' banked totals fill the Commons, and the split pays all of it, or none of
## it when every claim was caught.
func _check_pool(round_read: RoundRead) -> void:
	var pool: int = 0
	var paid: int = 0
	for seat: int in Seats.COUNT:
		if seat != round_read.landlord:
			pool += Banking.to_pool_units(round_read.banked[seat])
			paid += round_read.shares[seat]
	var forfeited: bool = not round_read.of(RunEvent.Type.COMMONS_FORFEITED).is_empty()
	assert_int(paid).is_equal(0 if forfeited else pool)


## A save made after a round's stakes were paid, mid-Set, resumes to the same state and
## log, and plays on to the same end.
func test_a_save_after_a_paid_round_resumes_to_the_same_totals() -> void:
	var no_modifiers: Array[ModifierDef] = []
	var checked: int = 0
	for seed_value: int in range(1, 7):
		var loop: RunLoop = _loop(seed_value)
		var script: RunScript = RunScript.new()
		while _count(loop, RunEvent.Type.STAKES_PAID) == 0 and script.act(loop):
			pass
		if loop.awaiting() == RunLoop.Awaiting.SET_OVER:
			continue
		var saved: Dictionary = JSON.parse_string(JSON.stringify(loop.record.to_dict()))
		var resumed: RunLoop = RunRecord.resume(
			saved, RunScript.bots(), SetConfig.new(), RunDefaults.PARAMS, no_modifiers
		)
		assert_object(resumed).is_not_null()
		assert_dict(resumed.state.to_dict()).is_equal(loop.state.to_dict())
		assert_array(_lines(resumed)).is_equal(_lines(loop))
		RunScript.new().play_until_set_over(loop)
		RunScript.new().play_until_set_over(resumed)
		assert_dict(resumed.state.to_dict()).is_equal(loop.state.to_dict())
		checked += 1
	assert_int(checked).is_greater(2)


func _count(loop: RunLoop, type: RunEvent.Type) -> int:
	var found: int = 0
	for event: RunEvent in loop.events():
		if event.type == type:
			found += 1
	return found


func _lines(loop: RunLoop) -> Array:
	var lines: Array = []
	for event: RunEvent in loop.events():
		lines.append(event.describe())
	return lines
