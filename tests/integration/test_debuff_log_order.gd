extends GdUnitTestSuite
## Where a round-start debuff's events stand in the run's log (ADR 0023): after the round's
## start and the kitty taken, as the rule says, so the table that plays the log shows the
## landlord named and the kitty taken before any card moves or any plot card is seized
## (fix 20: Levy's and Redistribution's cards passed during the bid). It holds when the
## seat is kept with no bid and when the player is the landlord.

## Seeds played for each debuff; enough that a kept seat and a landlord player both come.
const SEEDS: Array[int] = [11, 12, 13, 14, 15, 16, 17, 18]
const DEBUFFS: Array[String] = ["levy", "redistribution", "plot_seized"]
const ACTS: Array[RunEvent.Type] = [RunEvent.Type.CARDS_PASSED, RunEvent.Type.PLOT_SEIZED]


func _with_plot(state: RunState) -> void:
	for index: int in 2:
		state.inventory.plot.append(
			CardInstance.new(
				CardInstance.FIRST_PLOT_ID + index, Ranks.KING, index, CardInstance.Origin.PLOT
			)
		)


func test_a_debuff_acts_after_the_round_starts_and_the_kitty_is_taken() -> void:
	var seen: Dictionary[String, int] = {"acted": 0, "kept": 0, "yours": 0}
	for debuff_id: String in DEBUFFS:
		for seed_value: int in SEEDS:
			var loop: RunLoop = DebuffScript.loop_with(seed_value, debuff_id, 1, _with_plot)
			DebuffScript.play(loop)
			_check_rounds(loop.events(), "%s seed %d" % [debuff_id, seed_value], seen)
	assert_int(seen["acted"]).is_greater(0)
	assert_int(seen["kept"]).override_failure_message("no kept seat was played").is_greater(0)
	assert_int(seen["yours"]).override_failure_message("the player was never landlord").is_greater(
		0
	)


## With Levy and Redistribution both in force in one round, each move says which of the two
## made it: two moves are Levy's and three Redistribution's (fix 20b).
func test_each_move_names_the_debuff_that_made_it_with_both_in_force() -> void:
	var counted: Dictionary[String, int] = {"levy": 0, "redistribution": 0}
	for seed_value: int in SEEDS:
		var loop: RunLoop = DebuffScript.loop_with(seed_value, "levy", 1)
		var ladder: Array[String] = loop.state.debuff_ladder.duplicate()
		ladder[2] = "redistribution"
		loop.state.debuff_ladder.assign(ladder)
		DebuffScript.play(loop)
		var both: Array = DebuffScript.per_round(loop, RunEvent.Type.CARDS_PASSED).get(2, [])
		var levy: int = 0
		var redistribution: int = 0
		for event: RunEvent in both:
			assert_array(["levy", "redistribution"]).contains([event.debuff])
			if event.debuff == "levy":
				levy += 1
			else:
				redistribution += 1
		assert_int(levy).override_failure_message("seed %d" % seed_value).is_equal(2)
		assert_int(redistribution).override_failure_message("seed %d" % seed_value).is_equal(3)
		counted["levy"] += levy
		counted["redistribution"] += redistribution
	assert_int(counted["redistribution"]).is_equal(3 * SEEDS.size())


## Each round of the Set's log, from one deal to the next: every debuff event stands after
## the round's start and the kitty, and before the first play.
func _check_rounds(events: Array[RunEvent], where: String, seen: Dictionary[String, int]) -> void:
	var kept: bool = false
	var started: int = -1
	var kitty: int = -1
	var landlord: int = Seats.NONE
	for index: int in events.size():
		var event: RunEvent = events[index]
		match event.type:
			RunEvent.Type.DEALT:
				started = -1
				kitty = -1
			RunEvent.Type.SEAT_KEPT:
				kept = true
			RunEvent.Type.SEAT_LOST:
				kept = false
			RunEvent.Type.ROUND:
				var round_event: RoundEvent = event.round_event
				if round_event.type == RoundEvent.Type.ROUND_STARTED:
					started = index
					landlord = round_event.seat
				elif round_event.type == RoundEvent.Type.KITTY_TAKEN:
					kitty = index
				elif round_event.type == RoundEvent.Type.PLAYED and started >= 0:
					started = -2
		if not ACTS.has(event.type):
			continue
		var at: String = "%s: %s at %d" % [where, RunEvent.Type.keys()[event.type], index]
		(
			assert_int(started)
			. override_failure_message(at + " before the round started")
			. is_not_negative()
		)
		assert_int(kitty).override_failure_message(at + " before the kitty").is_greater(started)
		assert_int(index).override_failure_message(at).is_greater(kitty)
		seen["acted"] += 1
		if kept:
			seen["kept"] += 1
		if landlord == RunLoop.PLAYER:
			seen["yours"] += 1
