class_name ReformShelf
extends RefCounted
## Read-only view of the state store's Reforms: what is offered, at what price, and whether
## each can be bought now. Buying goes through the run controller.

var _counter: ReformCounter


func _init(counter: ReformCounter) -> void:
	_counter = counter


## Returns the Reform id in each slot; empty for one already enacted.
func stock() -> Array[String]:
	return _counter.stock()


## Returns the price in coupons of the Reform in `slot`.
func price(slot: int) -> int:
	return _counter.price(slot)


## True when the Reform in `slot` can be enacted now.
func can_buy(slot: int) -> bool:
	return _counter.check(slot) == RunShop.Reason.OK
