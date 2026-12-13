class_name GrainSpeculatorEffect
extends ModifierEffect
## Grain Speculator: each step by which a met Quota beats its target pays extra coupons and
## adds extra Resentment, on top of the base amounts. The norm's rise is unchanged.

## Parameter key: extra coupons per step.
const COUPONS: String = "coupons"
## Parameter key: extra Resentment per step.
const RESENTMENT: String = "resentment"


## Returns the parameters the effect needs: coupons and Resentment per step.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([COUPONS, RESENTMENT])


## Pays and adds for every step by which a met Quota beat its target.
func set_end(context: SetContext) -> void:
	if context.over_steps <= 0:
		return
	var paid: int = context.over_steps * parameters[COUPONS]
	context.add_coupons += paid
	context.add_resentment += context.over_steps * parameters[RESENTMENT]
	memo.fire(paid)
