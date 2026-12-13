class_name FalseReportEffect
extends CampaignEffect
## False Report: on the player's turn, adds a share of the Quota's target to its progress,
## raises the norm for every later Quota and raises Resentment. The norm steps wait in
## reported_steps until the next Quota starts, so this Quota's target is unchanged.

## Parameter key: percent of the Quota's target added to its progress.
const PERCENT: String = "percent"
## Parameter key: steps the norm rises by for every later Quota.
const STEPS: String = "steps"
## Parameter key: Resentment the report costs.
const RESENTMENT: String = "resentment"


## Returns the parameters the effect needs: progress percent, norm steps, Resentment.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([PERCENT, STEPS, RESENTMENT])


## Adds the reported progress, raises the norm and records the steps in reported_steps.
func apply(context: CampaignContext) -> void:
	var reported_progress: float = ModifierEffect.fraction(context.target * parameters[PERCENT])
	context.state.set_progress += reported_progress
	context.state.norm_steps += parameters[STEPS]
	context.state.reported_steps += parameters[STEPS]
	context.resent(parameters[RESENTMENT])
