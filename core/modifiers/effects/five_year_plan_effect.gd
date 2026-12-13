class_name FiveYearPlanEffect
extends ModifierEffect
## Five Year Plan: plays gain flat Zeal (in hundredths) for each Year of the run so far,
## including the current Year: one step in Year 1, eight in Year 8. Applies to the holder
## and the holder's teammate (SeatScope).

## Parameter key: flat Zeal each Year adds, in hundredths.
const ZEAL_PERCENT: String = "zeal_percent"


## Returns the parameters the effect needs: Zeal per Year.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([ZEAL_PERCENT])


## Adds the Zeal once per Year of the run so far.
func play_scored(context: PlayContext) -> void:
	context.add_zeal += fraction(parameters[ZEAL_PERCENT] * context.year)
