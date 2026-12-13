class_name VillageFates
extends RefCounted
## The roster rules that remove a family from the village. A family that starves is dead for
## the rest of the run; a risen villager whose boss Quota the player meets is deposed until
## the next Year. A boss never starves. Nothing here draws random numbers.


## At a Quota's end with Famine in its high band, starves the hungriest seated family if fewer
## than `per_year` have starved this Year. Ties go to the one fed least in this Quota's Commons
## split, then the later seat. Returns its family ID, or "".
static func starve(state: RunState, famine: MeterBands, per_year: int, set_log: SetLog) -> String:
	if state.roster.is_empty() or state.summaries.is_empty():
		return ""
	if famine.band(state.famine) != MeterBands.Band.HIGH or state.year_starved >= per_year:
		return ""
	var summary: SetSummary = state.summaries[-1]
	var chosen_seat: int = Seats.NONE
	var fewest: int = 0
	var hungriest: int = 0
	for seat: int in range(1, mini(state.table.size(), Seats.COUNT)):
		var family_id: String = state.table[seat]
		var entry: RosterEntry = Roster.entry(state, family_id)
		if entry == null or entry.status != RosterEntry.Status.ACTIVE:
			continue
		if family_id == state.boss_family:
			continue
		var fed: int = summary.count(family_id, SetSummary.Kind.FED)
		var hunger: int = state.villager_hunger.get(family_id, 0)
		var is_hungrier: bool = hunger > hungriest or (hunger == hungriest and fed <= fewest)
		if chosen_seat == Seats.NONE or is_hungrier:
			chosen_seat = seat
			fewest = fed
			hungriest = hunger
	if chosen_seat == Seats.NONE:
		return ""
	var starved: RosterEntry = Roster.entry(state, state.table[chosen_seat])
	starved.status = RosterEntry.Status.DEAD
	starved.return_timer = 0
	state.year_starved += 1
	set_log.add(RunEvent.new(RunEvent.Type.STARVED, chosen_seat, fewest, 0.0, starved.family_id))
	return starved.family_id


## Deposes the risen villager when a Quota against it is met. The boss pool never offers it
## again this run. Returns its family ID, or "".
static func depose(state: RunState, risen_boss_id: String, set_log: SetLog) -> String:
	if state.boss_id != risen_boss_id or state.boss_family.is_empty():
		return ""
	var entry: RosterEntry = Roster.entry(state, state.boss_family)
	if entry == null or entry.status != RosterEntry.Status.ACTIVE:
		return ""
	entry.status = RosterEntry.Status.DEPOSED
	var seat: int = state.table.find(entry.family_id)
	set_log.add(RunEvent.new(RunEvent.Type.DEPOSED, seat, 0, 0.0, entry.family_id))
	return entry.family_id


## Returns every deposed family to the village and resets the Year's starved count.
static func new_year(state: RunState, set_log: SetLog) -> void:
	state.year_starved = 0
	for entry: RosterEntry in state.roster:
		if entry.status != RosterEntry.Status.DEPOSED:
			continue
		entry.status = RosterEntry.Status.ACTIVE
		set_log.add(
			RunEvent.new(
				RunEvent.Type.ROSTER_CHANGED, Seats.NONE, entry.status, 0.0, entry.family_id
			)
		)


## True when the family is dead or deposed.
static func is_gone(state: RunState, family_id: String) -> bool:
	var entry: RosterEntry = Roster.entry(state, family_id)
	if entry == null:
		return false
	return entry.status == RosterEntry.Status.DEAD or entry.status == RosterEntry.Status.DEPOSED
