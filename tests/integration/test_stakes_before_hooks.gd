extends GdUnitTestSuite
## Every Cadre, Campaign and debuff that reads a round's totals reads them after the
## losers have paid (ADR 0047): the Gleaners and Model Commune grow the Commons the
## seizure has already filled, Overfulfillment doubles or voids the landlord's total with
## its rent in or its seized share out, and Overtime and Grain Tax take from what is left.

const SEEDS: int = 40


## A first Set with cadres and campaigns held and no debuff, so only they move a total
## past the stakes.
func _held_loop(seed_value: int, cadres: Array[String], campaigns: Array[String] = []) -> RunLoop:
	var state: RunState = RunState.new(seed_value)
	state.inventory.cadres.assign(cadres)
	state.inventory.consumables.assign(campaigns)
	var none: Array[ModifierDef] = []
	var loop: RunLoop = RunLoop.new(
		state, RunScript.bots(), DebuffScript.hard_sets(), RunDefaults.PARAMS, none
	)
	loop.start_set()
	return loop


## The rounds of seed after seed with cadre held where the Cadre fired and the stakes
## moved, until count are found.
func _fired_rounds(cadre: String, count: int) -> Array[RoundRead]:
	var found: Array[RoundRead] = []
	for seed_value: int in range(1, SEEDS + 1):
		var cadres: Array[String] = [cadre]
		var loop: RunLoop = _held_loop(seed_value, cadres)
		RunScript.new().play_until_set_over(loop)
		for at: RoundRead in RoundRead.read(loop.events()):
			var fired: bool = not at.of(RunEvent.Type.CADRE_FIRED).is_empty()
			if fired and not at.of(RunEvent.Type.STAKES_PAID).is_empty():
				found.append(at)
		if found.size() >= count:
			break
	return found


func _peasants_scaled(at: RoundRead, scale: float) -> void:
	var paid: PackedFloat64Array = at.after_stakes()
	assert_bool(at.winner != at.landlord).is_true()
	for seat: int in Seats.COUNT:
		var expected: float = paid[seat] if seat == at.landlord else paid[seat] * scale
		assert_float(at.banked[seat]).is_equal_approx(expected, 1e-6)


func test_the_gleaners_grow_a_commons_the_seizure_already_filled() -> void:
	var found: Array[RoundRead] = _fired_rounds("the_gleaners", 2)
	assert_int(found.size()).is_greater(0)
	for at: RoundRead in found:
		var grown: int = at.of(RunEvent.Type.CADRE_FIRED)[0].value
		_peasants_scaled(at, (100 + grown) / 100.0)


func test_model_commune_multiplies_a_commons_the_seizure_already_filled() -> void:
	var found: Array[RoundRead] = _fired_rounds("model_commune", 2)
	assert_int(found.size()).is_greater(0)
	for at: RoundRead in found:
		_peasants_scaled(at, 1.5)


func _first_turn_as_landlord(loop: RunLoop) -> bool:
	if loop.awaiting() != RunLoop.Awaiting.PLAYER_PLAY:
		return false
	return loop.round_state().public_view().history.is_empty()


## Overfulfillment staked on the first round the player leads as landlord, for seeds
## until it has been both won and lost.
func test_overfulfillment_settles_the_landlords_total_after_the_stakes() -> void:
	var outcomes: Dictionary[bool, bool] = {}
	for seed_value: int in range(1, SEEDS + 1):
		var loop: RunLoop = _held_loop(seed_value, [], ["overfulfillment"])
		var script: RunScript = RunScript.new()
		while not _first_turn_as_landlord(loop) and script.act(loop):
			pass
		if not _first_turn_as_landlord(loop):
			continue
		var none: Array[int] = []
		assert_int(loop.player_campaign(0, none)).is_equal(RunLoop.Reason.OK)
		var staked_round: int = loop.state.round_index
		while loop.state.round_index == staked_round and script.act(loop):
			pass
		var at: RoundRead = RoundRead.read(loop.events())[staked_round]
		var settled: Array[RunEvent] = at.of(RunEvent.Type.STAKE_SETTLED)
		assert_int(settled.size()).is_equal(1)
		var won: bool = settled[0].value == 1
		var paid: PackedFloat64Array = at.after_stakes()
		assert_float(at.banked[RunLoop.PLAYER]).is_equal_approx(
			paid[RunLoop.PLAYER] * 2.0 if won else 0.0, 1e-6
		)
		# A lost stake voids what is left; the seized share is already the peasants'.
		for seat: int in [1, 2]:
			assert_float(at.banked[seat]).is_equal_approx(paid[seat], 1e-6)
		outcomes[won] = true
		if outcomes.size() == 2:
			break
	assert_int(outcomes.size()).is_equal(2)


## The player's landlord rounds with debuff in force, across seeds.
func _landlord_rounds(debuff: String) -> Array[RoundRead]:
	var found: Array[RoundRead] = []
	for seed_value: int in range(1, SEEDS + 1):
		var loop: RunLoop = DebuffScript.loop_with(seed_value, debuff)
		DebuffScript.play(loop)
		# In force from the second round on.
		for at: RoundRead in RoundRead.read(loop.events()).slice(1):
			if at.landlord == RunLoop.PLAYER and not at.of(RunEvent.Type.STAKES_PAID).is_empty():
				found.append(at)
		if found.size() >= 3:
			break
	return found


func test_overtime_voids_a_lost_landlords_total_after_the_seizure() -> void:
	var lost: int = 0
	for at: RoundRead in _landlord_rounds("overtime"):
		var paid: PackedFloat64Array = at.after_stakes()
		var voided: Array[RunEvent] = at.of(RunEvent.Type.BANK_VOIDED)
		if at.player_won():
			assert_array(voided).is_empty()
			assert_float(at.banked[RunLoop.PLAYER]).is_equal_approx(paid[RunLoop.PLAYER], 1e-6)
			continue
		lost += 1
		assert_float(voided[0].amount).is_equal_approx(paid[RunLoop.PLAYER], 1e-6)
		assert_float(at.banked[RunLoop.PLAYER]).is_equal(0.0)
		for seat: int in [1, 2]:
			assert_float(at.banked[seat]).is_equal_approx(paid[seat], 1e-6)
	assert_int(lost).is_greater(0)


func test_grain_tax_takes_its_share_of_the_landlords_total_after_the_stakes() -> void:
	var found: Array[RoundRead] = _landlord_rounds("grain_tax")
	assert_int(found.size()).is_greater(0)
	for at: RoundRead in found:
		var paid: float = at.after_stakes()[RunLoop.PLAYER]
		var taxed: float = minf(ceilf(paid * 20 / 100.0), paid)
		assert_float(at.of(RunEvent.Type.GRAIN_TAXED)[0].amount).is_equal_approx(taxed, 1e-6)
		assert_float(at.banked[RunLoop.PLAYER]).is_equal_approx(paid - taxed, 1e-6)
