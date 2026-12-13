class_name TraitShifts
extends RefCounted
## Family traits that change with a run meter. While a meter is in a shift's band or above, a
## seated family plays with the shift's trait level instead of its own; below it, the family's
## own drifted level applies. The family's hunger and Denunciation then adjust the levels
## (VillagerStates), except on a boss's seat, where only honesty changes. Tier is never
## touched, nor are a mirrored family's ambition and liking (BotConfig.take_traits).

## The honesty trait, whose shifted seats apply() reports.
const HONESTY: String = "honesty"


## Sets every seated family's traits from the meters and its own counts. A holding shift sets
## a trait's base, which the family's hunger and Denunciation then adjust, except on a boss's
## seat. Honesty comes from the family's own counts, or the lower of that and the shift's.
## Returns the seats whose honesty a shift holds now.
static func apply(
	state: RunState, configs: Array[BotConfig], book: VillageBook, meters: MeterTable
) -> Array[int]:
	var honesty_shifted: Array[int] = []
	if state.roster.is_empty():
		return honesty_shifted
	for seat: int in range(1, Seats.COUNT):
		var entry: RosterEntry = Roster.entry(state, state.table[seat])
		if entry == null:
			continue
		var family: FamilyDef = Roster.definition(book, entry)
		var base_personality: Personality = Roster.personality_for(book, entry, state.drift)
		var honesty: Personality.Level = VillagerStates.honesty(
			base_personality.honesty, state, entry.family_id, meters
		)
		var traits: Personality = base_personality.duplicate()
		for shift: TraitShift in family.shifts:
			if holds(shift, state, meters):
				traits.set(shift.trait_name, shift.level)
				if shift.trait_name == HONESTY:
					honesty_shifted.append(seat)
		if honesty_shifted.has(seat):
			honesty = mini(honesty, traits.honesty) as Personality.Level
		if entry.family_id != state.boss_family:
			traits = VillagerStates.in_play(traits, state, entry.family_id, meters)
		traits.honesty = honesty
		configs[seat].take_traits(traits)
	return honesty_shifted


## True when the shift's meter is in its band or above.
static func holds(shift: TraitShift, state: RunState, meters: MeterTable) -> bool:
	return meters.bands(shift.meter).band(RunMeters.value(state, shift.meter)) >= shift.band


## Counts each need claim above `fair` in `events` from `from_index` on, made by a seat in
## `seats` (whose honesty a shift held), as shifted claims the player saw for the dossier.
static func note_claims(
	state: RunState, seats: Array[int], events: Array[RunEvent], from_index: int, fair: int
) -> void:
	for index: int in range(from_index, events.size()):
		var event: RunEvent = events[index]
		if event.type == RunEvent.Type.NEED_DECLARED and seats.has(event.seat):
			if event.value > fair:
				state.observations.add(state.table[event.seat], Observations.Kind.SHIFTED_CLAIMS)


## Returns a family's first honesty shift, which the dossier shows for its shifted claims, or
## null if it has none.
static func seen_shift(book: VillageBook, state: RunState, family_id: String) -> TraitShift:
	var entry: RosterEntry = Roster.entry(state, family_id)
	var family: FamilyDef = (
		book.family(family_id) if entry == null else Roster.definition(book, entry)
	)
	if family == null:
		return null
	for shift: TraitShift in family.shifts:
		if shift.trait_name == HONESTY:
			return shift
	return null
