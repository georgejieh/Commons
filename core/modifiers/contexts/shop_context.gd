class_name ShopContext
extends RefCounted
## Passed to the shop-open hook.

## The player's seat, visiting the shop.
var seat: int
## Number of Cadres the state store shows fewer this visit (Short Supply); hooks may modify it.
var cadre_cut: int = 0
## Black market rerolls this visit that cost nothing (Back Door); hooks may modify it.
var free_market_rerolls: int = 0


func _init(
	seat_value: int,
) -> void:
	seat = seat_value
