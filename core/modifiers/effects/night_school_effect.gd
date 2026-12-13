class_name NightSchoolEffect
extends ModifierEffect
## Night School: Singles and Pairs gain flat Zeal (in hundredths), for the holder and the
## holder's teammate (SeatScope).

## Parameter key: flat Zeal each Single or Pair adds, in hundredths.
const ZEAL_PERCENT: String = "zeal_percent"
## Hand types it applies to.
const SMALL_PLAYS: Array[Pattern.Type] = [Pattern.Type.SINGLE, Pattern.Type.PAIR]


## Returns the parameters the effect needs: the Zeal.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([ZEAL_PERCENT])


## Adds the Zeal to a Single or a Pair.
func play_scored(context: PlayContext) -> void:
	if SMALL_PLAYS.has(context.pattern.type):
		context.add_zeal += fraction(parameters[ZEAL_PERCENT])
