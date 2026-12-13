class_name CampaignShelf
extends RefCounted
## Read-only view of a shop's Campaigns: what is offered, at what price, and whether each
## can be bought now. Buying goes through the run controller.

var _counter: CampaignCounter


func _init(counter: CampaignCounter) -> void:
	_counter = counter


## Returns the Campaign id in each slot; empty for one already bought.
func stock() -> Array[String]:
	return _counter.stock()


## Returns the price in coupons of the Campaign in `slot`.
func price(slot: int) -> int:
	return _counter.price(slot)


## True when the Campaign in `slot` can be bought now.
func can_buy(slot: int) -> bool:
	return _counter.check(slot) == RunShop.Reason.OK


## True when the Campaign in `slot` was sold back this visit and cannot be bought until the
## next.
func is_sold_back(slot: int) -> bool:
	return _counter.check(slot) == RunShop.Reason.SOLD_BACK


## True when the player holds the maximum number of Campaigns.
func is_full() -> bool:
	return not _counter.has_room()
