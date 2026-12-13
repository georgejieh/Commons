class_name AnonymousLetterEffect
extends CampaignEffect
## Anonymous Letter: on the player's turn, before they play, forces the next seat to pass
## if it would answer the player's play. A pass or a round-ending play wastes it.

## Parameter key: Resentment the Letter costs.
const RESENTMENT: String = "resentment"


## Returns the parameters the effect needs: its Resentment cost.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([RESENTMENT])


## Refuses a second Letter in the same turn.
func check(context: CampaignContext) -> Reason:
	if context.flags.letter_armed:
		return Reason.ALREADY_USED
	return Reason.OK


## Arms the Letter and adds its Resentment.
func apply(context: CampaignContext) -> void:
	context.flags.letter_armed = true
	context.resent(parameters[RESENTMENT])
