class_name OwnerStampEffect
extends ModifierEffect
## Red Ink: cards stamped with the holder's mark score extra Grain, but only when the holder
## plays them; a stamped card dealt to anyone else is ordinary. Scores only the holder's
## plays (SeatScope).

## Parameter key: Grain a card stamped by the holder adds when scored.
const GRAIN: String = "grain"


## Returns the parameters the effect needs: the Grain.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([GRAIN])


## Adds the Grain to a scored card stamped with the holder's mark.
func card_scored(context: CardContext) -> void:
	if context.card.owner_stamp() == holder_seat:
		context.grain += parameters[GRAIN]
