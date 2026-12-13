class_name ReliefGrainEffect
extends CampaignEffect
## Relief Grain: lowers Famine through the meter path, never below 0. The reverse of Grain
## Loan, on the same meter row.

## Parameter key: Famine the relief removes.
const FAMINE: String = "famine"


## Returns the parameters the effect needs: the Famine to lower.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([FAMINE])


## Lowers Famine.
func apply(context: CampaignContext) -> void:
	context.move_meter(CampaignContext.FAMINE_SOURCE, -parameters[FAMINE])
