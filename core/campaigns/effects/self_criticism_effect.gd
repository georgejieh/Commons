class_name SelfCriticismEffect
extends CampaignEffect
## Self-Criticism: lowers Resentment and raises Denunciation through the normal meter path,
## so setbacks and the death check apply.

## Parameter key: Resentment removed.
const RESENTMENT: String = "resentment"
## Parameter key: Denunciation added.
const DENUNCIATION: String = "denunciation"


## Returns the parameters the effect needs: Resentment lowered and Denunciation raised.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([RESENTMENT, DENUNCIATION])


## Lowers Resentment and raises Denunciation through the meter path.
func apply(context: CampaignContext) -> void:
	context.relent(parameters[RESENTMENT])
	context.move_meter(CampaignContext.DENUNCIATION_SOURCE, parameters[DENUNCIATION])
