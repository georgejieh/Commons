class_name CanteenEffect
extends ModifierEffect
## Canteen: each Trio, Trio with a Single and Trio with a Pair adds flat Zeal (in
## hundredths) for the holder and the holder's teammate (SeatScope).

## Parameter key: flat Zeal each Trio adds, in hundredths.
const ZEAL_PERCENT: String = "zeal_percent"
## Hand types it applies to.
const TRIOS: Array[Pattern.Type] = [
	Pattern.Type.TRIO, Pattern.Type.TRIO_SINGLE, Pattern.Type.TRIO_PAIR
]


## Returns the parameters the effect needs: the Zeal.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([ZEAL_PERCENT])


## Adds the Zeal to a Trio play.
func play_scored(context: PlayContext) -> void:
	if TRIOS.has(context.pattern.type):
		context.add_zeal += fraction(parameters[ZEAL_PERCENT])
