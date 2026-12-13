class_name RationCutEffect
extends ModifierEffect
## Reduces the Zeal of each of the holder's plays by a flat amount.

## Parameter key: Zeal each of the holder's plays loses, in hundredths.
const ZEAL_PERCENT: String = "zeal_percent"


## Requires the Zeal amount.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([ZEAL_PERCENT])


## Subtracts the Zeal from each of the holder's plays.
func play_scored(context: PlayContext) -> void:
	if context.seat == holder_seat:
		context.add_zeal -= fraction(parameters[ZEAL_PERCENT])
