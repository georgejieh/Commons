class_name BookkeeperEffect
extends ModifierEffect
## The Bookkeeper: at a Quota's end, before it pays, the player earns coupons for every `per`
## coupons held, up to `cap`.

## Parameter key: coupons held that make one lot.
const PER: String = "per"
## Parameter key: coupons each lot pays.
const COUPONS: String = "coupons"
## Parameter key: maximum coupons paid at a Quota's end.
const CAP: String = "cap"


## Returns the parameters the effect needs: lot size, payout per lot and cap.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([PER, COUPONS, CAP])


## Pays for each lot of held coupons, up to the cap, and records that it fired.
func set_end(context: SetContext) -> void:
	@warning_ignore("integer_division")
	var lots: int = context.coupons / parameters[PER]
	var paid: int = mini(lots * parameters[COUPONS], parameters[CAP])
	if paid > 0:
		context.add_coupons += paid
		memo.fire(paid)
