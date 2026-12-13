class_name Bosses
extends RefCounted
## Chooses who runs each boss Set. The last boss is always the New Landlord. Before that,
## odd Years bring an official and even Years a risen villager, falling back to an official
## when none is left. Officials do not repeat until all have run. Draws use the events
## stream.

## Family ID used when no one villager held the landlord seat through a whole Set.
const NO_FAMILY: String = ""


## Returns the boss for the state's Year, recording the family or official used.
static func choose(
	state: RunState, pool: BossPool, years: int, stream: RandomStream
) -> ModifierDef:
	if state.year >= years:
		return pool.new_landlord
	var fresh: Array[String] = []
	for family_id: String in state.risen:
		if not state.risen_used.has(family_id) and _can_sit(state, family_id):
			fresh.append(family_id)
	if state.year % 2 == 0 and not fresh.is_empty():
		var family_id: String = fresh[stream.next_int(0, fresh.size() - 1)]
		state.risen_used.append(family_id)
		state.boss_family = family_id
		return pool.risen
	return _official(state, pool, stream)


# A risen family can be the boss only while active in the village: not dead, deposed or in
# reeducation. A run with no roster seats anyone.
static func _can_sit(state: RunState, family_id: String) -> bool:
	if state.roster.is_empty():
		return true
	var entry: RosterEntry = Roster.entry(state, family_id)
	return entry != null and entry.status == RosterEntry.Status.ACTIVE


## Returns the family that held every round's landlord seat in a Set, or NO_FAMILY. A
## round's holder is the seat named by its SEAT_KEPT or SEAT_LOST event.
static func full_set_holder(events: Array[RunEvent], table: Array[String], player: int) -> String:
	var holder: int = Seats.NONE
	for event: RunEvent in events:
		if event.type != RunEvent.Type.SEAT_KEPT and event.type != RunEvent.Type.SEAT_LOST:
			continue
		if holder != Seats.NONE and event.seat != holder:
			return NO_FAMILY
		holder = event.seat
	if holder == Seats.NONE or holder == player:
		return NO_FAMILY
	return table[holder]


## Destroys up to `count` held Cadres, drawn at random. Returns their IDs.
static func purge(inventory: RunInventory, count: int, stream: RandomStream) -> Array[String]:
	var destroyed: Array[String] = []
	for index: int in mini(count, inventory.cadres.size()):
		var slot: int = stream.next_int(0, inventory.cadres.size() - 1)
		destroyed.append(inventory.cadres[slot])
		inventory.cadres.remove_at(slot)
	return destroyed


static func _official(state: RunState, pool: BossPool, stream: RandomStream) -> ModifierDef:
	var unused: Array[ModifierDef] = []
	for official: ModifierDef in pool.officials:
		if not state.officials_used.has(official.id):
			unused.append(official)
	if unused.is_empty():
		state.officials_used.clear()
		unused = pool.officials.duplicate()
	var chosen: ModifierDef = unused[stream.next_int(0, unused.size() - 1)]
	state.officials_used.append(chosen.id)
	return chosen
