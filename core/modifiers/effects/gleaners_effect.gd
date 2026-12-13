class_name GleanersEffect
extends ModifierEffect
## The Gleaners: when the holder is a peasant and the peasants win a round, the Commons
## grows by `percent` for each card left in the landlord's hand, before it is split. Stacks
## with other multipliers; pays nothing if the landlord holds it.

## Parameter key: percent the Commons grows by for each card the landlord holds.
const PERCENT: String = "percent"


## Returns the parameters the effect needs: the percent.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([PERCENT])


## Grows the Commons when the peasants win with the holder among them, and records the fire.
func round_end(context: RoundContext) -> void:
	var peasants_won: bool = context.winner != Seats.NONE and context.winner != context.landlord
	if not SeatScope.is_peasant(holder_seat, context.landlord):
		return
	if not peasants_won or context.landlord_cards <= 0:
		return
	var grown: int = parameters[PERCENT] * context.landlord_cards
	context.commons_scale *= fraction(100 + grown)
	memo.fire(grown)
