class_name RoundTotals
extends RefCounted
## Applies the round-end multipliers to each seat's total, then the round's stakes (ADR
## 0047): the losing side gives the side that won a share of what it scored. RoundScoring
## scores the plays.

## The divisor that turns a whole-number percent into a fraction.
const PERCENT: float = 100.0


## Each seat's round total: its score times the round-end multiplier for how the round finished.
static func totals(
	scores: PackedFloat64Array,
	landlord: int,
	winner: int,
	finish: RoundEvent.Finish,
	rules: RuleSet
) -> PackedFloat64Array:
	var landlord_won: bool = winner == landlord
	var result: PackedFloat64Array = PackedFloat64Array()
	for seat: int in scores.size():
		var side_won: bool = (seat == landlord) == landlord_won
		var multiplier: float = Scorer.round_multiplier(finish, seat == winner, side_won, rules)
		result.append(Scorer.round_total(scores[seat], multiplier))
	return result


## Moves the losing side's share of totals, in place, to the side that won, and returns
## how much moved. A landlord's win takes rent from each peasant; a peasants' win seizes
## the landlord's share, half to each peasant, the lower seat taking an odd point, so all
## of it reaches the Commons. Each share is params' percent of a total of zero or more,
## rounded down to a whole point; a total below zero gives nothing. The totals keep their
## sum. A round with no winner moves nothing.
static func stakes(
	round_totals: PackedFloat64Array,
	landlord: int,
	winner: int,
	params: ScoreParams = Scorer.DEFAULT_PARAMS
) -> float:
	if winner == Seats.NONE:
		return 0.0
	var peasants: Array[int] = []
	for seat: int in round_totals.size():
		if seat != landlord:
			peasants.append(seat)
	if winner == landlord:
		var rent: float = 0.0
		for seat: int in peasants:
			var paid: float = _share(round_totals[seat], params.loser_pays_percent)
			round_totals[seat] -= paid
			rent += paid
		round_totals[landlord] = Scorer.clamp_score(round_totals[landlord] + rent)
		return rent
	var seized: float = _share(round_totals[landlord], params.loser_pays_percent)
	round_totals[landlord] -= seized
	var half: float = floorf(seized / 2.0)
	round_totals[peasants[0]] = Scorer.clamp_score(round_totals[peasants[0]] + seized - half)
	round_totals[peasants[1]] = Scorer.clamp_score(round_totals[peasants[1]] + half)
	return seized


## percent of total, rounded down to a whole point; nothing from a total below zero.
static func _share(total: float, percent: int) -> float:
	if total <= 0.0:
		return 0.0
	return floorf(total * percent / PERCENT)
