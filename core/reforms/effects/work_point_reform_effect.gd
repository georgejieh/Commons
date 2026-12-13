class_name WorkPointReformEffect
extends ReformEffect
## Work-Point Reform: every Quota met pays more coupons.

## Parameter key: extra coupons paid per Quota met.
const COUPONS: String = "coupons"


## Requires the extra coupons.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([COUPONS])


## Returns the extra coupons per Quota met.
func quota_coupons() -> int:
	return parameters[COUPONS]
