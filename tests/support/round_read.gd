class_name RoundRead
extends RefCounted
## One played round read back from a Set's log, for the tests of what a round banks (ADR
## 0047): who held the seat and who won, each seat's plays' scores and banked total, the
## Commons shares, and every other run event the round logged.

## The round's landlord.
var landlord: int = Seats.NONE
## The seat that went out first.
var winner: int = Seats.NONE
## How the round ended.
var finish: RoundEvent.Finish = RoundEvent.Finish.NORMAL
## Each seat's plays' scores summed, before the round's multipliers.
var scores: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0])
## Each seat's ROUND_SCORED total.
var banked: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0])
## Each seat's Commons share, 0 for the landlord.
var shares: PackedInt64Array = PackedInt64Array([0, 0, 0])
## Every run event the round logged once it started, round play left out.
var logged: Array[RunEvent] = []


## Every round in events, in order.
static func read(events: Array[RunEvent]) -> Array[RoundRead]:
	var rounds: Array[RoundRead] = []
	var at: RoundRead = null
	for event: RunEvent in events:
		if event.round_event != null:
			var played: RoundEvent = event.round_event
			if played.type == RoundEvent.Type.ROUND_STARTED:
				at = RoundRead.new()
				at.landlord = played.seat
				rounds.append(at)
			elif played.type == RoundEvent.Type.ROUND_ENDED:
				at.winner = played.seat
				at.finish = played.value as RoundEvent.Finish
			continue
		if at == null:
			continue
		at.logged.append(event)
		match event.type:
			RunEvent.Type.PLAY_SCORED:
				at.scores[event.seat] += event.amount
			RunEvent.Type.ROUND_SCORED:
				at.banked[event.seat] = event.amount
			RunEvent.Type.SHARE_PAID:
				at.shares[event.seat] = event.value
	return rounds


## The round's events of type, in order.
func of(type: RunEvent.Type) -> Array[RunEvent]:
	var found: Array[RunEvent] = []
	for event: RunEvent in logged:
		if event.type == type:
			found.append(event)
	return found


## The totals the round's own rules give, with the losers' share moved to the winners:
## what every Cadre, Campaign and debuff after them reads.
func after_stakes(params: ScoreParams = Scorer.DEFAULT_PARAMS) -> PackedFloat64Array:
	var totals: PackedFloat64Array = RoundTotals.totals(
		scores, landlord, winner, finish, RuleSet.default_rules()
	)
	RoundTotals.stakes(totals, landlord, winner, params)
	return totals


## True when the player's side won the round.
func player_won(player: int = 0) -> bool:
	return (winner == landlord) == (landlord == player)
