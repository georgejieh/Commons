extends GdUnitTestSuite
## Played splits pay a caught liar nothing (ADR 0047), through the run loop: villagers who
## always lie and a player who claims above the fair half. A caught claim is paid nothing
## and the other claim takes the whole pool; a caught player still takes the caught_lie
## row; a caught villager its own Denunciation; and a split with every claim caught pays
## nobody, logs the pool lost and raises the Commons shortfall.

const SEEDS: int = 60


func _loop(seed_value: int) -> RunLoop:
	var bots: Array[BotConfig] = RunScript.bots()
	for config: BotConfig in bots:
		config.honesty = 0.0
	var none: Array[ModifierDef] = []
	var loop: RunLoop = RunLoop.new(
		RunState.new(seed_value), bots, DebuffScript.hard_sets(), RunDefaults.PARAMS, none
	)
	loop.start_set()
	return loop


func _caught(at: RoundRead) -> Array[int]:
	var seats: Array[int] = []
	for event: RunEvent in at.of(RunEvent.Type.AUDITED):
		if event.value == 1:
			seats.append(event.seat)
	return seats


func _rise(at: RoundRead, meter: String) -> int:
	var risen: int = 0
	for event: RunEvent in at.of(RunEvent.Type.METER_CHANGED):
		if event.text == meter:
			risen += event.value
	return risen


func test_caught_claims_are_paid_nothing_and_still_cost_denunciation() -> void:
	var seen: Dictionary[String, bool] = {}
	var lie_row: int = RunDefaults.METERS.source(RunMeters.CAUGHT_LIE).amount
	var short_row: int = RunDefaults.METERS.source(RunMeters.COMMONS_SHORTFALL).amount
	for seed_value: int in range(1, SEEDS + 1):
		var loop: RunLoop = _loop(seed_value)
		RunScript.new().play_until_set_over(loop)
		for at: RoundRead in RoundRead.read(loop.events()):
			var caught: Array[int] = _caught(at)
			if caught.is_empty():
				continue
			var pool: int = 0
			for seat: int in Seats.COUNT:
				if seat != at.landlord:
					pool += Banking.to_pool_units(at.banked[seat])
			var forfeits: Array[RunEvent] = at.of(RunEvent.Type.COMMONS_FORFEITED)
			for seat: int in caught:
				assert_int(at.shares[seat]).is_equal(0)
			if caught.size() == 2:
				assert_int(forfeits.size()).is_equal(1)
				assert_int(forfeits[0].value).is_equal(pool)
				assert_int(_rise(at, RunMeters.FAMINE)).is_greater_equal(short_row)
				seen["all"] = true
			else:
				assert_array(forfeits).is_empty()
				var other: int = 3 - at.landlord - caught[0]
				assert_int(at.shares[other]).is_equal(pool)
				seen["player" if caught[0] == RunLoop.PLAYER else "villager"] = true
			if caught.has(RunLoop.PLAYER):
				assert_int(_rise(at, RunMeters.DENUNCIATION)).is_greater_equal(lie_row)
			var denounced: Array[RunEvent] = at.of(RunEvent.Type.VILLAGER_DENOUNCED)
			assert_int(denounced.size()).is_equal(caught.size() - caught.count(RunLoop.PLAYER))
		if seen.size() == 3:
			break
	assert_array(seen.keys()).contains_exactly_in_any_order(["player", "villager", "all"])
