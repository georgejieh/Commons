class_name HiddenReservesEffect
extends ModifierEffect
## Hidden Reserves: the holder's kickers score their Grain, which kickers normally do not.
## A kicker scores as printed, regardless of the rank a wild card stands for.


## Adds the Grain of each kicker in the play.
func play_scored(context: PlayContext) -> void:
	for rank: int in context.kicker_cards:
		context.add_grain += context.card_grain[rank]
