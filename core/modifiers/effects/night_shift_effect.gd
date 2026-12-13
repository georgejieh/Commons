class_name NightShiftEffect
extends ModifierEffect
## Night Shift: on the holder's first chance to pass each round, they must play if any card
## combination they hold beats the table; with none, they pass and the rule is used up.


## Makes the holder's first chance to pass each round a must-answer when a play beats the table.
func build_ruleset(context: RulesetContext) -> void:
	if context.seat == holder_seat:
		context.params.must_answer_once = true
