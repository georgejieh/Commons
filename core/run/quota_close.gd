class_name QuotaClose
extends RefCounted
## Closes a Quota after its last round: Cadre payouts, the reward or the Famine of a miss,
## household hunger, village fates and memory, corruption, Resentment and Denunciation.

var _state: RunState
var _log: SetLog
var _stack: ModifierStack
var _meters: MeterTable
var _params: RunParams


func _init(
	state: RunState, set_log: SetLog, stack: ModifierStack, meters: MeterTable, params: RunParams
) -> void:
	_state = state
	_log = set_log
	_stack = stack
	_meters = meters
	_params = params


## Closes the Quota against `target`, the target in force for it, with rewards and steps
## from `sets`.
func close(sets: SetConfig, target: float) -> void:
	var met: bool = _state.set_progress >= target
	var steps: int = sets.over_steps(_state.set_progress, target) if met else 0
	# Cadres that pay at a Quota's end are paid before the Quota reward.
	var ending: SetContext = SetContext.new(_state.set_index, met)
	ending.coupons = _state.coupons
	ending.over_steps = steps
	_stack.run_set_end(ending)
	_state.coupons += ending.add_coupons
	RunCadres.announce(_state, _log, RunLoop.PLAYER)
	if met:
		_state.coupons += sets.reward(_state.set_type) + RunReforms.quota_coupons(_state)
		_overfulfil(sets, steps)
	else:
		var famine: int = _meters.source(RunMeters.MISSED_TARGET).amount
		RunMeters.apply_amount(
			_state,
			RunMeters.MISSED_TARGET,
			RunReforms.missed_famine(_state, famine),
			_meters,
			_stack,
			_params,
			RunLoop.PLAYER,
			_log.events()
		)
	# Hunger must be updated before starvation reads it.
	VillagerStates.close_quota(
		_state, RunLoop.PLAYER, sets, _log.events(), _meters, _params.meter_max
	)
	# Starvation runs before reeducation, so a starved family is never reeducated.
	VillageFates.starve(_state, _meters.famine, RunDefaults.VILLAGE.starvations_per_year, _log)
	if met:
		VillageFates.depose(_state, RunPools.BOSSES.risen.id, _log)
	_reeducate_villagers()
	_state.memory.record(_state.summaries[-1])
	_record_style_and_risen()
	count_standing_by()
	CorruptionEvents.close_quota(_state, _log.events(), _params.base_need)
	var held: int = Resentment.private_cadres(_state.inventory.cadres, RunLoop.all_cadres())
	Resentment.add(
		_state,
		held * RunDefaults.RESENTMENT.private_cadre,
		Resentment.PRIVATE_CADRE,
		RunDefaults.RESENTMENT,
		_log.events()
	)
	Resentment.add(
		_state,
		steps * RunDefaults.RESENTMENT.overfulfilment,
		Resentment.OVERFULFILMENT,
		RunDefaults.RESENTMENT,
		_log.events()
	)
	# Resentment a Cadre adds for the over-fulfilment steps (Grain Speculator).
	Resentment.add(
		_state, ending.add_resentment, Resentment.CADRE, RunDefaults.RESENTMENT, _log.events()
	)
	var owed: int = Resentment.denunciation(_state.resentment, RunDefaults.RESENTMENT)
	if owed > 0:
		RunMeters.apply_amount(
			_state,
			RunMeters.RESENTMENT,
			owed,
			_meters,
			_stack,
			_params,
			RunLoop.PLAYER,
			_log.events()
		)
	_stack.clear()
	_state.landlord_seat = Seats.NONE
	_state.deck_order.clear()
	_log.add(
		RunEvent.new(RunEvent.Type.SET_ENDED, Seats.NONE, 1 if met else 0, _state.set_progress)
	)
	if steps > 0:
		_log.add(RunEvent.new(RunEvent.Type.OVERFULFILLED, RunLoop.PLAYER, steps))


## Records a Set cut short by death: folds the round in play into the Set summary and the
## summary into the village memory, as for a finished Set.
func cut_short() -> void:
	_log.end_round(_state, RunLoop.PLAYER)
	_state.memory.record(_state.summaries[-1])
	CorruptionEvents.close_quota(_state, _log.events(), _params.base_need)


## Pays the over-fulfilment bonus and raises the norm for later Sets. The steps stay in
## `over_steps` until the next Set starts, so RunLoop.target() still reflects this Set.
func _overfulfil(sets: SetConfig, steps: int) -> void:
	_state.coupons += sets.over_bonus(steps)
	_state.norm_steps += steps
	_state.over_steps = steps


## Sends each family marked by its own Denunciation to reeducation and resets its count.
func _reeducate_villagers() -> void:
	# Sorted: a save sorts its keys, so insertion order would not survive a reload.
	var families: Array[String] = []
	families.assign(_state.villager_denunciation.keys())
	families.sort()
	for family_id: String in families:
		if VillagerStates.watch(_state, family_id, _meters) != VillagerStates.Watch.MARKED:
			continue
		var entry: RosterEntry = Roster.entry(_state, family_id)
		if entry == null or entry.status != RosterEntry.Status.ACTIVE:
			continue
		Roster.reeducate(_state, family_id, RunDefaults.VILLAGE)
		_state.villager_denunciation[family_id] = 0
		_log.add(
			RunEvent.new(RunEvent.Type.ROSTER_CHANGED, Seats.NONE, entry.status, 0.0, family_id)
		)


## Keeps the player's last few Sets of play, and marks a villager who held the landlord
## seat all Set as risen.
func _record_style_and_risen() -> void:
	_state.styles.append(PlayerStyle.from_events(_log.events(), RunLoop.PLAYER))
	while _state.styles.size() > RunPools.BOSSES.style_sets:
		_state.styles.pop_front()
	var holder: String = Bosses.full_set_holder(_log.events(), _state.table, RunLoop.PLAYER)
	if holder != Bosses.NO_FAMILY and not _state.risen.has(holder):
		_state.risen.append(holder)


## Counts consecutive Sets without the landlord seat. Past the grace, each costs more
## Famine up to a maximum. The last free Set and every costing Set are logged.
## close() calls it; it is public for tests and tools.
func count_standing_by() -> void:
	if YearClass.held_seat(_log.events(), RunLoop.PLAYER):
		_state.seatless_sets = 0
		return
	_state.seatless_sets += 1
	var steps: int = mini(_state.seatless_sets - _params.seat_grace_sets, _params.seat_max_steps)
	# Before the last free Set, or past it with no steps to pay (maximum of 0).
	if steps < 0 or (steps == 0 and _state.seatless_sets > _params.seat_grace_sets):
		return
	var before: int = _state.famine
	if steps > 0:
		var each: int = _meters.source(RunMeters.STOOD_BY).amount
		var logged: Array[RunEvent] = _log.events()
		RunMeters.apply_amount(
			_state,
			RunMeters.STOOD_BY,
			steps * each,
			_meters,
			_stack,
			_params,
			RunLoop.PLAYER,
			logged
		)
	_log.add(
		RunEvent.new(RunEvent.Type.STOOD_BY, RunLoop.PLAYER, steps, float(_state.famine - before))
	)
