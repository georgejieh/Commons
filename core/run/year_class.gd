class_name YearClass
extends RefCounted
## The player's class at a run's end: landlord if they held the landlord seat in at least half
## the rounds of the final Year, peasant otherwise. RunState keeps the Year's two counts.


## Counts a finished round, and whether the player was its landlord.
static func count_round(state: RunState, landlord: int, player: int) -> void:
	state.year_rounds += 1
	if landlord == player:
		state.year_landlord_rounds += 1


## Resets the Year's counts.
static func new_year(state: RunState) -> void:
	state.year_rounds = 0
	state.year_landlord_rounds = 0


## True when `seat` held the landlord seat in any round of `events`; a round's holder is the
## seat named by its SEAT_KEPT or SEAT_LOST event.
static func held_seat(events: Array[RunEvent], seat: int) -> bool:
	for event: RunEvent in events:
		var ends_round: bool = (
			event.type == RunEvent.Type.SEAT_KEPT or event.type == RunEvent.Type.SEAT_LOST
		)
		if ends_round and event.seat == seat:
			return true
	return false


## True when the player held the landlord seat in at least half of the Year's rounds; a Year
## with no rounds is a peasant's.
static func is_landlord(state: RunState) -> bool:
	return state.year_rounds > 0 and state.year_landlord_rounds * 2 >= state.year_rounds
