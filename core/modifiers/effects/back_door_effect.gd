class_name BackDoorEffect
extends ModifierEffect
## Back Door: the first reroll of each black market visit is free.

## Number of free rerolls per visit; fixed by the rule, not tunable.
const FREE_REROLLS: int = 1


## Makes the first black market reroll of the visit free.
func shop_open(context: ShopContext) -> void:
	context.free_market_rerolls += FREE_REROLLS
