class_name RationCouponEffect
extends ModifierEffect
## Pays coupons for every Nth pass the player makes in a Quota, up to a cap per Quota.
## Forced passes count. The count resets at each Quota's end.

## Parameter key: passes needed per payout.
const PASSES: String = "passes"
## Parameter key: coupons each payout earns.
const COUPONS: String = "coupons"
## Parameter key: most coupons earned in a Quota.
const CAP: String = "cap"
## Memo key: passes counted this Quota.
const PASSED: String = "passed"
## Memo key: coupons earned this Quota.
const EARNED: String = "earned"


## Requires the passes per payout, the coupons and the cap.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([PASSES, COUPONS, CAP])


## Counts the player's passes and pays on every Nth, up to the cap.
func turn_taken(context: TurnContext) -> void:
	if not context.is_pass() or context.seat != holder_seat or context.seat != context.player:
		return
	var passed: int = memo.add(PASSED, 1)
	var earned: int = memo.value(EARNED)
	if passed % parameters[PASSES] != 0 or earned >= parameters[CAP]:
		return
	var paid: int = mini(parameters[COUPONS], parameters[CAP] - earned)
	memo.put(EARNED, earned + paid)
	context.coupons += paid
	memo.fire(paid)


## Resets the pass count and the earnings at the Quota's end.
func set_end(_context: SetContext) -> void:
	memo.put(PASSED, 0)
	memo.put(EARNED, 0)


## Returns the coupons earned, the passes counted, and "earned/cap" as the badge.
func state_values() -> Dictionary[String, Variant]:
	var earned: int = memo.value(EARNED)
	return {
		"earned": earned,
		"passed": memo.value(PASSED),
		"count": "%d/%d" % [earned, parameters[CAP]],
	}
