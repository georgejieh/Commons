class_name SurplusPay
extends RefCounted
## Pays coupons for the Surplus cards the player scores, up to a per-round maximum from the
## score params; villagers are never paid. The paid count resets each deal and is not saved,
## since a save replays the round's plays.

var _paid: int = 0


## Resets the round's count of coupons paid.
func start_round() -> void:
	_paid = 0


## Pays for the scored Surplus cards in `surplus_cards` and returns a ScoreStep for each card
## that paid, in play order.
func pay(state: RunState, surplus_cards: Array[int], params: ScoreParams) -> Array[ScoreStep]:
	var steps: Array[ScoreStep] = []
	for card_id: int in surplus_cards:
		var coupons: int = mini(params.surplus_coupons, params.surplus_round_most - _paid)
		if coupons <= 0:
			break
		_paid += coupons
		state.coupons += coupons
		var step: ScoreStep = ScoreStep.new(
			ScoreStep.Figure.COUPONS, ScoreStep.Source.MARK, ScoreStep.Op.ADD, coupons, 0.0, coupons
		)
		step.card_id = card_id
		step.source_id = CardInstance.SURPLUS
		steps.append(step)
	return steps
