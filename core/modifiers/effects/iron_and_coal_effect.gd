class_name IronAndCoalEffect
extends ModifierEffect
## Iron and Coal: every scored spade and club adds flat Grain, for the holder and the
## holder's teammate (SeatScope). Jokers have no suit.

## Parameter key: flat Grain each spade and club adds.
const GRAIN: String = "grain"
## Spade suit index; suits run in deck order: spade, heart, club, diamond.
const SPADE: int = 0
## Club suit index.
const CLUB: int = 2


## Returns the parameters the effect needs: the Grain.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([GRAIN])


## Adds the Grain to a scored spade or club.
func card_scored(context: CardContext) -> void:
	var suit: int = context.card.suit()
	if suit == SPADE or suit == CLUB:
		context.grain += parameters[GRAIN]
