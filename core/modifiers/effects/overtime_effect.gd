class_name OvertimeEffect
extends ModifierEffect
## Overtime: the holder banks a round's score only if their side goes out first.


## Voids the holder's bank when their side lost the round.
func round_end(context: RoundContext) -> void:
	if context.side_lost(holder_seat):
		context.bank_voided = true
