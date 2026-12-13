class_name RoundRead
extends RefCounted
## One round read back from a Set's log: landlord, winner, each seat's play scores and banked
## total, Commons shares and the other run events logged.

## The round's landlord.
var landlord: int = Seats.NONE
## The seat that went out first.
var winner: int = Seats.NONE
## How the round ended.
var finish: RoundEvent.Finish = RoundEvent.Finish.NORMAL
## Each seat's play scores summed, before the round's multipliers.
var scores: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0])
## Each seat's ROUND_SCORED total.
var banked: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0])
## Each seat's Commons share, 0 for the landlord.
var shares: PackedInt64Array = PackedInt64Array([0, 0, 0])
## Every run event logged after the round started, excluding round play events.
var logged: Array[RunEvent] = []


## Returns every round in `events`, in order.
static func read(events: Array[RunEvent]) -> Array[RoundRead]:
	var rounds: Array[RoundRead] = []
	var current: RoundRead = null
	for event: RunEvent in events:
		if event.round_event != null:
			var played: RoundEvent = event.round_event
			if played.type == RoundEvent.Type.ROUND_STARTED:
				current = RoundRead.new()
				current.landlord = played.seat
				rounds.append(current)
			elif played.type == RoundEvent.Type.ROUND_ENDED:
				current.winner = played.seat
				current.finish = played.value as RoundEvent.Finish
			continue
		if current == null:
			continue
		current.logged.append(event)
		match event.type:
			RunEvent.Type.PLAY_SCORED:
				current.scores[event.seat] += event.amount
			RunEvent.Type.ROUND_SCORED:
				current.banked[event.seat] = event.amount
			RunEvent.Type.SHARE_PAID:
				current.shares[event.seat] = event.value
	return rounds


## Returns the round's logged events of `type`, in order.
func of(type: RunEvent.Type) -> Array[RunEvent]:
	var found: Array[RunEvent] = []
	for event: RunEvent in logged:
		if event.type == type:
			found.append(event)
	return found


## Returns the round totals after the losers' share moves to the winners; this is what
## Cadres, Campaigns and debuffs read.
func after_stakes(params: ScoreParams = Scorer.DEFAULT_PARAMS) -> PackedFloat64Array:
	var totals: PackedFloat64Array = RoundTotals.totals(
		scores, landlord, winner, finish, RuleSet.default_rules()
	)
	RoundTotals.stakes(totals, landlord, winner, params)
	return totals


## True when the player's side won the round.
func player_won(player: int = 0) -> bool:
	return (winner == landlord) == (landlord == player)
