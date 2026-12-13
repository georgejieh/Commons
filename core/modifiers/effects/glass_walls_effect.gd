class_name GlassWallsEffect
extends ModifierEffect
## Glass Walls: both other seats see the holder's hand in their views.


## Shows the holder's hand to the other seats.
func build_ruleset(context: RulesetContext) -> void:
	if context.seat == holder_seat:
		context.params.hand_shown = true
