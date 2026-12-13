class_name TractorStationEffect
extends ModifierEffect
## Adds flat Zeal to Airplane plays, with or without wings, for the holder and the holder's
## teammate.

## Parameter key: flat Zeal each Airplane adds, in hundredths.
const ZEAL_PERCENT: String = "zeal_percent"
## Hand types counted: Airplane with no wings, with Singles and with Pairs.
const AIRPLANES: Array[Pattern.Type] = [
	Pattern.Type.AIRPLANE, Pattern.Type.AIRPLANE_SINGLES, Pattern.Type.AIRPLANE_PAIRS
]


## Requires the Zeal amount.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([ZEAL_PERCENT])


## Adds the Zeal to an Airplane play.
func play_scored(context: PlayContext) -> void:
	if AIRPLANES.has(context.pattern.type):
		context.add_zeal += fraction(parameters[ZEAL_PERCENT])
