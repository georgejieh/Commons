class_name InformersRewardEffect
extends ModifierEffect
## Informer's Reward: each villager an audit catches lying earns the player coupons. The
## player's own caught lie earns nothing.

## Parameter key: coupons each caught villager earns.
const COUPONS: String = "coupons"


## Returns the parameters the effect needs: coupons per caught villager.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([COUPONS])


## Pays the player for each villager caught, when the player holds the Cadre.
func need_settled(context: NeedContext) -> void:
	if holder_seat != context.player:
		return
	var paid: int = context.caught_villagers() * parameters[COUPONS]
	if paid > 0:
		context.coupons += paid
		memo.fire(paid)
