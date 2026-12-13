class_name ObservationFold
extends RefCounted
## Folds one round's events into the run's Observations for every villager but the player.
## `families` maps seats to family IDs.


## Counts one round's events into `observations`, for every seat but `player`.
static func fold_round(
	observations: Observations, events: Array[RunEvent], player: int, families: Array[String]
) -> void:
	var landlord: int = Seats.NONE
	var trick_holder: int = Seats.NONE
	for event: RunEvent in events:
		if event.type == RunEvent.Type.BID and event.seat != player:
			observations.add(families[event.seat], Observations.Kind.BIDS)
			if event.value == 1:
				observations.add(families[event.seat], Observations.Kind.CALLS)
		if event.round_event == null:
			continue
		var played: RoundEvent = event.round_event
		var family: String = families[played.seat] if played.seat != Seats.NONE else ""
		var watched: bool = played.seat != player and played.seat != Seats.NONE
		match played.type:
			RoundEvent.Type.ROUND_STARTED:
				landlord = played.seat
				if watched:
					observations.add(family, Observations.Kind.LANDLORD_ROUNDS)
			RoundEvent.Type.TRICK_WON:
				trick_holder = Seats.NONE
			RoundEvent.Type.PASSED:
				if watched:
					observations.add(family, Observations.Kind.PASSES)
			RoundEvent.Type.PLAYED:
				if watched:
					_count_play(observations, family, played, trick_holder, landlord)
				trick_holder = played.seat
			RoundEvent.Type.ROUND_ENDED:
				if watched:
					observations.add(family, Observations.Kind.WENT_OUT)


static func _count_play(
	observations: Observations, family: String, played: RoundEvent, trick_holder: int, landlord: int
) -> void:
	var type: Pattern.Type = played.pattern.type
	if type == Pattern.Type.BOMB or type == Pattern.Type.ROCKET:
		observations.add(family, Observations.Kind.BOMBS)
	var answered_teammate: bool = (
		trick_holder != Seats.NONE
		and trick_holder != played.seat
		and played.seat != landlord
		and trick_holder != landlord
	)
	if answered_teammate:
		observations.add(family, Observations.Kind.BEAT_TEAMMATE)
