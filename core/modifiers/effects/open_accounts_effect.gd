class_name OpenAccountsEffect
extends ModifierEffect
## Open Accounts: each round the player declares no more than their true need as a peasant,
## Resentment falls. A round as landlord declares nothing and does not count.

## Parameter key: Resentment removed for an honest declaration.
const RESENTMENT: String = "resentment"


## Returns the parameters the effect needs: the Resentment.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([RESENTMENT])


## Lowers Resentment when the player declared honestly as a peasant.
func need_settled(context: NeedContext) -> void:
	if holder_seat != context.player or not context.declared_honestly():
		return
	context.resentment_fall += parameters[RESENTMENT]
	memo.fire(parameters[RESENTMENT])
