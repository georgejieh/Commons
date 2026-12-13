class_name TypeShareEffect
extends ModifierEffect
## Cuts the holder's plays of one hand type to a percentage of their Grain (including Grain
## Cadres added) or of their finished total.

## Parameter key: hand type to cut.
const TYPE: String = "type"
## Parameter key: share kept, in percent.
const PERCENT: String = "percent"
## Parameter key: 1 cuts the finished total; 0 cuts Grain only.
const WHOLE: String = "whole"


## Requires the hand type, the share kept and whether to cut the whole total.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([TYPE, PERCENT, WHOLE])


## Cuts the holder's plays of the type to the share, on the Grain or on the finished total.
func play_scored(context: PlayContext) -> void:
	if context.seat != holder_seat or context.pattern.type != parameters[TYPE]:
		return
	var share: float = fraction(parameters[PERCENT])
	if parameters[WHOLE] == 1:
		context.total_scale *= share
	else:
		context.add_grain -= (context.grain + context.add_grain) * (1.0 - share)
