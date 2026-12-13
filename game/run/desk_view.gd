class_name DeskView
extends RefCounted
## Read-only view of a shop's desk: whether it is open, whether it has marked a card this
## visit, its enhancement or stamp, its price, and why it would refuse a card. A use goes
## through RunController.mark_card.

var _desk: MarkDesk
var _state: RunState


func _init(desk: MarkDesk, state: RunState) -> void:
	_desk = desk
	_state = state


## True when the desk marks a card this visit.
func is_open() -> bool:
	return _desk.is_open


## True once the desk has marked a card this visit.
func used() -> bool:
	return _desk.used()


## Returns the enhancement on offer, or CardInstance.NO_ID at a desk that stamps.
func offer() -> String:
	return _desk.offer


## True when the desk stamps cards instead of enhancing them.
func stamps() -> bool:
	return _desk.stamps()


## Returns the desk's current price in coupons, including any raise from the books.
func price() -> int:
	return _desk.price()


## Returns the household's current coupons.
func coupons() -> int:
	return _state.coupons


## True while the desk is open, unused and the coupons cover its price.
func affordable() -> bool:
	return is_open() and not used() and _state.coupons >= price()


## Returns the string key giving why the desk would refuse deck card `card_id`, or "" when
## it would mark it.
func refusal(card_id: int) -> String:
	match _desk.check(card_id, RunLoop.PLAYER):
		MarkDesk.Reason.OK:
			return ""
		MarkDesk.Reason.TOO_POOR:
			return "deck.refused.poor"
		MarkDesk.Reason.ALREADY_MARKED:
			return "deck.refused.stamped" if stamps() else "deck.refused.marked"
	return "deck.refused.used"
