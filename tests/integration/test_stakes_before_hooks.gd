extends GdUnitTestSuite
## Everything that reads a round's totals reads them after the losers have paid: Gleaners and
## Model Commune grow the Commons the seizure has already filled, Overfulfillment doubles or
## voids the landlord's total with its rent in or its seized share out, and Overtime and
## Grain Tax take from what is left.

const SEEDS: int = 40


## A first Set with the given cadres and campaigns held and no debuff, so only they change a
## total past the stakes.
func _held_loop(seed_value: int, cadres: Array[String], campaigns: Array[String] = []) -> RunLoop:
	var state: RunState = RunState.new(seed_value)
	state.inventory.cadres.assign(cadres)
	state.inventory.consumables.assign(campaigns)
	var no_modifiers: Array[ModifierDef] = []
	var loop: RunLoop = RunLoop.new(
		state, RunScript.bots(), DebuffScript.hard_sets(), RunDefaults.PARAMS, no_modifiers
	)
	loop.start_set()
	return loop


## Collects `count` rounds, searching seed after seed, in which `cadre` is held, fired and
## the stakes moved the totals.
func _fired_rounds(cadre: String, count: int) -> Array[RoundRead]:
	var found: Array[RoundRead] = []
	for seed_value: int in range(1, SEEDS + 1):
		var cadres: Array[String] = [cadre]
		var loop: RunLoop = _held_loop(seed_value, cadres)
		RunScript.new().play_until_set_over(loop)
		for round_read: RoundRead in RoundRead.read(loop.events()):
			var fired: bool = not round_read.of(RunEvent.Type.CADRE_FIRED).is_empty()
			if fired and not round_read.of(RunEvent.Type.STAKES_PAID).is_empty():
				found.append(round_read)
		if found.size() >= count:
			break
	return found


func _peasants_scaled(round_read: RoundRead, scale: float) -> void:
	var paid: PackedFloat64Array = round_read.after_stakes()
	assert_bool(round_read.winner != round_read.landlord).is_true()
	for seat: int in Seats.COUNT:
		var expected: float = paid[seat] if seat == round_read.landlord else paid[seat] * scale
		assert_float(round_read.banked[seat]).is_equal_approx(expected, 1e-6)


func test_the_gleaners_grow_a_commons_the_seizure_already_filled() -> void:
	var found: Array[RoundRead] = _fired_rounds("the_gleaners", 2)
	assert_int(found.size()).is_greater(0)
	for round_read: RoundRead in found:
		var grown: int = round_read.of(RunEvent.Type.CADRE_FIRED)[0].value
		_peasants_scaled(round_read, (100 + grown) / 100.0)


func test_model_commune_multiplies_a_commons_the_seizure_already_filled() -> void:
	var found: Array[RoundRead] = _fired_rounds("model_commune", 2)
	assert_int(found.size()).is_greater(0)
	for round_read: RoundRead in found:
		_peasants_scaled(round_read, 1.5)


func _first_turn_as_landlord(loop: RunLoop) -> bool:
	if loop.awaiting() != RunLoop.Awaiting.PLAYER_PLAY:
		return false
	return loop.round_state().public_view().history.is_empty()


## Stakes Overfulfillment on the first round the player leads as landlord, over seeds until
## it has been both won and lost.
func test_overfulfillment_settles_the_landlords_total_after_the_stakes() -> void:
	var outcomes: Dictionary[bool, bool] = {}
	for seed_value: int in range(1, SEEDS + 1):
		var loop: RunLoop = _held_loop(seed_value, [], ["overfulfillment"])
		var script: RunScript = RunScript.new()
		while not _first_turn_as_landlord(loop) and script.act(loop):
			pass
		if not _first_turn_as_landlord(loop):
			continue
		var empty_list: Array[int] = []
		assert_int(loop.player_campaign(0, empty_list)).is_equal(RunLoop.Reason.OK)
		var staked_round: int = loop.state.round_index
		while loop.state.round_index == staked_round and script.act(loop):
			pass
		var round_read: RoundRead = RoundRead.read(loop.events())[staked_round]
		var settled: Array[RunEvent] = round_read.of(RunEvent.Type.STAKE_SETTLED)
		assert_int(settled.size()).is_equal(1)
		var won: bool = settled[0].value == 1
		var paid: PackedFloat64Array = round_read.after_stakes()
		assert_float(round_read.banked[RunLoop.PLAYER]).is_equal_approx(
			paid[RunLoop.PLAYER] * 2.0 if won else 0.0, 1e-6
		)
		# A lost stake voids what is left; the seized share is already the peasants'.
		for seat: int in [1, 2]:
			assert_float(round_read.banked[seat]).is_equal_approx(paid[seat], 1e-6)
		outcomes[won] = true
		if outcomes.size() == 2:
			break
	assert_int(outcomes.size()).is_equal(2)


## The player's landlord rounds with `debuff` in force, across seeds.
func _landlord_rounds(debuff: String) -> Array[RoundRead]:
	var found: Array[RoundRead] = []
	for seed_value: int in range(1, SEEDS + 1):
		var loop: RunLoop = DebuffScript.loop_with(seed_value, debuff)
		DebuffScript.play(loop)
		# In force from the second round on.
		for round_read: RoundRead in RoundRead.read(loop.events()).slice(1):
			if (
				round_read.landlord == RunLoop.PLAYER
				and not round_read.of(RunEvent.Type.STAKES_PAID).is_empty()
			):
				found.append(round_read)
		if found.size() >= 3:
			break
	return found


func test_overtime_voids_a_lost_landlords_total_after_the_seizure() -> void:
	var lost: int = 0
	for round_read: RoundRead in _landlord_rounds("overtime"):
		var paid: PackedFloat64Array = round_read.after_stakes()
		var voided: Array[RunEvent] = round_read.of(RunEvent.Type.BANK_VOIDED)
		if round_read.player_won():
			assert_array(voided).is_empty()
			assert_float(round_read.banked[RunLoop.PLAYER]).is_equal_approx(
				paid[RunLoop.PLAYER], 1e-6
			)
			continue
		lost += 1
		assert_float(voided[0].amount).is_equal_approx(paid[RunLoop.PLAYER], 1e-6)
		assert_float(round_read.banked[RunLoop.PLAYER]).is_equal(0.0)
		for seat: int in [1, 2]:
			assert_float(round_read.banked[seat]).is_equal_approx(paid[seat], 1e-6)
	assert_int(lost).is_greater(0)


func test_grain_tax_takes_its_share_of_the_landlords_total_after_the_stakes() -> void:
	var found: Array[RoundRead] = _landlord_rounds("grain_tax")
	assert_int(found.size()).is_greater(0)
	for round_read: RoundRead in found:
		var paid: float = round_read.after_stakes()[RunLoop.PLAYER]
		var taxed: float = minf(ceilf(paid * 20 / 100.0), paid)
		assert_float(round_read.of(RunEvent.Type.GRAIN_TAXED)[0].amount).is_equal_approx(
			taxed, 1e-6
		)
		assert_float(round_read.banked[RunLoop.PLAYER]).is_equal_approx(paid - taxed, 1e-6)
