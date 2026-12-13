class_name GrainLoanEffect
extends CampaignEffect
## Grain Loan: gives Coupons and raises Famine through the normal meter path, so setbacks
## and the death check apply.

## Parameter key: Coupons the loan gives.
const COUPONS: String = "coupons"
## Parameter key: Famine the loan costs.
const FAMINE: String = "famine"


## Returns the parameters the effect needs: Coupons and Famine.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([COUPONS, FAMINE])


## Gives the Coupons, logs them and raises Famine.
func apply(context: CampaignContext) -> void:
	context.state.coupons += parameters[COUPONS]
	context.add_event(
		RunEvent.new(RunEvent.Type.COUPONS_GAINED, context.player, parameters[COUPONS])
	)
	context.move_meter(CampaignContext.FAMINE_SOURCE, parameters[FAMINE])
