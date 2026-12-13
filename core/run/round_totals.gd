class_name RoundTotals
extends RefCounted
## Applies round-end multipliers to each seat's total, then the stakes: the losing side
## gives the winners a share of what it scored.

## Divisor that converts a whole-number percent to a fraction.
const PERCENT: float = 100.0


## Each seat's round total: its score times the round-end multiplier.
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


## Moves the losing side's share of `round_totals`, in place, to the winners and returns
## the amount moved. A landlord win takes a share from each peasant. A peasant win takes
## the landlord's share and splits it between the peasants, the lower seat taking an odd
## point. Each share is the params' percent of a non-negative total, rounded down. The
## sum is unchanged. A round with no winner moves nothing.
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


## `percent` of `total`, rounded down to a whole point; 0 for a non-positive total.
static func _share(total: float, percent: int) -> float:
	if total <= 0.0:
		return 0.0
	return floorf(total * percent / PERCENT)
