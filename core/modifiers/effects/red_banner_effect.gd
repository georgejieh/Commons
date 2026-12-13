class_name RedBannerEffect
extends ModifierEffect
## Adds flat Grain for every scored heart and diamond, for the holder and the holder's
## teammate. Jokers have no suit.

## Parameter key: flat Grain each heart and diamond adds.
const GRAIN: String = "grain"
## Suit index of hearts; suits run in deck order: spade, heart, club, diamond.
const HEART: int = 1
## Suit index of diamonds.
const DIAMOND: int = 3


## Requires the Grain amount.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([GRAIN])


## Adds the Grain when the scored card is a heart or diamond.
func card_scored(context: CardContext) -> void:
	var suit: int = context.card.suit()
	if suit == HEART or suit == DIAMOND:
		context.grain += parameters[GRAIN]
