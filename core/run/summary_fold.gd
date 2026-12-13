class_name SummaryFold
extends RefCounted
## Folds one round's events into the Set's summary: what the player did to each villager.
## The Anonymous Letter counts as the player's denunciation of the family it forces to pass,
## teammate or not; a Letter wasted on nobody denounces nobody.


## Adds one round's events to `summary`. `families` maps seats to family IDs.
static func fold_round(
	summary: SetSummary, events: Array[RunEvent], player: int, families: Array[String]
) -> void:
	var landlord: int = Seats.NONE
	var top_seat: int = Seats.NONE
	var player_banked: bool = false
	for event: RunEvent in events:
		if event.round_event != null:
			var played_event: RoundEvent = event.round_event
			match played_event.type:
				RoundEvent.Type.ROUND_STARTED:
					landlord = played_event.seat
				RoundEvent.Type.TRICK_WON:
					top_seat = Seats.NONE
				RoundEvent.Type.PLAYED:
					if (
						played_event.seat == player
						and top_seat != Seats.NONE
						and top_seat != player
					):
						_count_answer(
							summary, played_event.pattern, top_seat, landlord, player, families
						)
					top_seat = played_event.seat
		elif event.type == RunEvent.Type.ROUND_SCORED and event.seat == player:
			player_banked = landlord != player and Banking.to_pool_units(event.amount) > 0
		elif event.type == RunEvent.Type.SHARE_PAID and event.seat != player:
			if player_banked and event.value > 0:
				summary.add(families[event.seat], SetSummary.Kind.FED)
		elif event.type == RunEvent.Type.PASS_FORCED and event.seat != player:
			summary.add(families[event.seat], SetSummary.Kind.DENOUNCED)


static func _count_answer(
	summary: SetSummary,
	pattern: Pattern,
	top_seat: int,
	landlord: int,
	player: int,
	families: Array[String]
) -> void:
	if pattern.type == Pattern.Type.BOMB or pattern.type == Pattern.Type.ROCKET:
		summary.add(families[top_seat], SetSummary.Kind.BOMBED)
	if player != landlord and top_seat != landlord:
		summary.add(families[top_seat], SetSummary.Kind.BETRAYED)
