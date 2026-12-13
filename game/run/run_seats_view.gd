# gdlint: disable=max-public-methods
# A read-only view: one getter for each thing a page reads of the seats.
class_name RunSeatsView
extends RefCounted
## View of who sits at the table: the families in the villagers' seats, their names, voices
## and what the player has seen of them, the player's name, and how the run ended. Built by
## RunController as controller.seats.

var _loop: RunLoop


func _init(loop: RunLoop) -> void:
	_loop = loop


## True when the run seats the village's roster, as a full run does. The demo seats two
## fixed villagers instead.
func has_village() -> bool:
	return not _loop.state.roster.is_empty()


## True for a full run, the only kind that shows the one-time tooltips.
func is_full_run() -> bool:
	return _loop.state.identity.is_full()


## Returns the family in `seat`, or null when the run has no roster.
func seated_family(seat: int) -> FamilyDef:
	var entry: RosterEntry = _seated(seat)
	return null if entry == null else Roster.definition(RunDefaults.VILLAGE, entry)


## Returns the surname string key for `seat`, or "" when the run has no roster.
func seated_name_key(seat: int) -> String:
	var entry: RosterEntry = _seated(seat)
	return "" if entry == null else Roster.name_key(RunDefaults.VILLAGE, entry)


## Returns the full name of the family in `seat`, such as "Jianguo Wang", or its surname
## alone in a run that names nobody, as in the demo.
func seated_full_name(seat: int) -> String:
	return RunPeople.seat_full_name(_loop.state, seat)


## Returns the voice of the family in `seat` with this generation's drift, or null with no
## roster.
func seated_voice(seat: int) -> VoiceProfile:
	return RunPeople.seat_voice(_loop.state, seat)


## Returns the player's full name, or their surname alone in a run that names nobody.
func player_name() -> String:
	return RunPeople.player_full_name(_loop.state)


## Returns the surname string key of a roster family, or "" if the roster lacks it.
func family_name_key(family_id: String) -> String:
	var entry: RosterEntry = Roster.entry(_loop.state, family_id)
	return "" if entry == null else Roster.name_key(RunDefaults.VILLAGE, entry)


## True when the family in `seat` is gone from the village: dead, or deposed until the next
## Year.
func seat_gone(seat: int) -> bool:
	var state: RunState = _loop.state
	if seat <= 0 or seat >= state.table.size():
		return false
	return VillageFates.is_gone(state, state.table[seat])


## True when any seated family remembers anything of the player.
func remembers_seated() -> bool:
	var state: RunState = _loop.state
	for seat: int in range(1, state.table.size()):
		var family: String = state.table[seat]
		if not state.memory.counts.has(family):
			continue
		for count: float in state.memory.counts[family]:
			if count != 0.0:
				return true
	return false


## Returns the dossier line for claims the family in `seat` made while a trait shift held,
## or "" until the player has seen one.
func shift_line(seat: int) -> String:
	var state: RunState = _loop.state
	if seat <= 0 or seat >= state.table.size():
		return ""
	var family_id: String = state.table[seat]
	var count: int = state.observations.count(family_id, Observations.Kind.SHIFTED_CLAIMS)
	var shift: TraitShift = TraitShifts.seen_shift(RunDefaults.VILLAGE, state, family_id)
	if count == 0 or shift == null:
		return ""
	var band_start: int = RunDefaults.METERS.bands(shift.meter).least(shift.band)
	return tr(shift.seen_key).format({"count": count, "at": band_start})


## Returns how hungry the family in `seat` is; NONE in a run without a roster.
func seat_hunger(seat: int) -> VillagerStates.Hunger:
	var family_id: String = _seated_id(seat)
	if family_id.is_empty():
		return VillagerStates.Hunger.NONE
	return VillagerStates.hunger(_loop.state, family_id, RunDefaults.METERS)


## Returns how closely the brigade watches the family in `seat`; NONE without a roster.
func seat_watch(seat: int) -> VillagerStates.Watch:
	var family_id: String = _seated_id(seat)
	if family_id.is_empty():
		return VillagerStates.Watch.NONE
	return VillagerStates.watch(_loop.state, family_id, RunDefaults.METERS)


## True when the family in `seat` came back from reeducation as this Set began, per the
## Set's log. Always false in a run without a roster.
func seat_back(seat: int) -> bool:
	var family_id: String = _seated_id(seat)
	if family_id.is_empty():
		return false
	for event: RunEvent in _loop.events():
		var changed: bool = event.type == RunEvent.Type.ROSTER_CHANGED
		if changed and event.value == RosterEntry.Status.ACTIVE and event.text == family_id:
			return true
	return false


## Returns how the family in `seat` remembers the player, as Endings.disposition gives it:
## "warm", "wary" or "bitter", or "" in a run without a roster.
func seat_disposition(seat: int) -> String:
	var family_id: String = _seated_id(seat)
	if family_id.is_empty():
		return ""
	return Endings.disposition(
		_loop.state.memory, family_id, RunDefaults.MEMORY, Endings.DEFAULT_PARAMS
	)


## Returns the hunger band that a hunger `value` falls in.
func hunger_at(value: int) -> VillagerStates.Hunger:
	return VillagerStates.hunger_at(value, RunDefaults.METERS)


## Returns the watch band that a household Denunciation `value` falls in.
func watch_at(value: int) -> VillagerStates.Watch:
	return VillagerStates.watch_at(value, RunDefaults.METERS)


## Returns the Set summary string key for a household whose hunger moved into another band
## at the Quota's close, by the band reached and the direction; "" when the band is
## unchanged.
func hunger_line_key(event: RunEvent) -> String:
	var new_band: VillagerStates.Hunger = hunger_at(roundi(event.amount))
	var old_band: VillagerStates.Hunger = hunger_at(roundi(event.amount) - event.value)
	if new_band == old_band:
		return ""
	if new_band == VillagerStates.Hunger.NONE:
		return "summary.fed"
	if new_band == VillagerStates.Hunger.STARVING:
		return "summary.starving"
	return "summary.hungry" if old_band == VillagerStates.Hunger.NONE else "summary.eased"


## Returns the string keys of the marks on the seat card of `seat`, hunger first.
func mark_keys(seat: int) -> Array[String]:
	var keys: Array[String] = []
	match seat_hunger(seat):
		VillagerStates.Hunger.HUNGRY:
			keys.append("seat.mark.hungry")
		VillagerStates.Hunger.STARVING:
			keys.append("seat.mark.starving")
	match seat_watch(seat):
		VillagerStates.Watch.WATCHED:
			keys.append("seat.mark.watched")
		VillagerStates.Watch.MARKED:
			keys.append("seat.mark.marked")
	return keys


## Returns the run's history lines, family by family (HistoryView.run_lines); `name_of`
## maps a family id to its name.
func history_lines(name_of: Callable) -> PackedStringArray:
	return HistoryView.run_lines(_loop.state, name_of)


## Returns how the run ended, for the ending screen, computed from the run state alone.
func ending() -> EndingView:
	return EndingView.of(_loop.state, RunPeople.player_surname(_loop.state))


# A copy of the roster entry in `seat`, or null when the run has no roster.
func _seated(seat: int) -> RosterEntry:
	var state: RunState = _loop.state
	if state.roster.is_empty() or seat <= 0 or seat >= state.table.size():
		return null
	var entry: RosterEntry = Roster.entry(state, state.table[seat])
	return null if entry == null else RosterEntry.from_dict(entry.to_dict())


# The family id in `seat` in a run with a roster, or "".
func _seated_id(seat: int) -> String:
	var state: RunState = _loop.state
	if state.roster.is_empty() or seat <= 0 or seat >= state.table.size():
		return ""
	return state.table[seat]
