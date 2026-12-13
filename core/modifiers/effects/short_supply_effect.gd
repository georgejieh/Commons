class_name ShortSupplyEffect
extends ModifierEffect
## Makes the next state store show fewer Cadres. Stacks with rationing.

## Parameter key: number of Cadres removed from the store.
const CADRES: String = "cadres"


## Requires the number of Cadres removed.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([CADRES])


## Removes Cadres from the visit.
func shop_open(context: ShopContext) -> void:
	context.cadre_cut += parameters[CADRES]
