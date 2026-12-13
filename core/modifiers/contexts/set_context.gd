class_name SetContext
extends RefCounted
## Passed to the Set-end hook.

## Index of the Set that just ended.
var set_index: int
## True when the Set's Quota was met.
var target_met: bool
## The player's coupons before the Quota pays.
var coupons: int = 0
## Coupons to add to the player's; hooks may modify it.
var add_coupons: int = 0
## Steps by which a met Quota beat its target; 0 for a missed one.
var over_steps: int = 0
## Resentment to add for those steps; hooks may modify it.
var add_resentment: int = 0


func _init(
	set_index_value: int,
	target_met_value: bool,
) -> void:
	set_index = set_index_value
	target_met = target_met_value
