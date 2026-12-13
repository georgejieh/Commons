class_name LoudspeakerEffect
extends ModifierEffect
## Loudspeaker: the holder's 2s and jokers played as Singles gain flat Zeal (in hundredths).
## Uses the printed rank, so a wild card standing in as a 2 does not count.

## Parameter key: flat Zeal a 2 or joker Single adds, in hundredths.
const ZEAL_PERCENT: String = "zeal_percent"


## Returns the parameters the effect needs: the Zeal.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([ZEAL_PERCENT])


## Adds the Zeal to a Single whose card is printed as a 2 or a joker.
func play_scored(context: PlayContext) -> void:
	if context.pattern.type != Pattern.Type.SINGLE:
		return
	if context.body_cards.size() == 1 and context.body_cards[0] >= Ranks.TWO:
		context.add_zeal += fraction(parameters[ZEAL_PERCENT])
