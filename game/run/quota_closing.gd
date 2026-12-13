class_name QuotaClosing
extends RefCounted
## What a Set paid and cost as its Quota closed, for the Quota report: the coupons The
## Bookkeeper paid and how far Famine rose. Read from the Set's events after its last round
## was scored.

## Id of the Cadre that pays coupons as a Quota closes, before the Quota pays.
const BOOKKEEPER: String = "the_bookkeeper"

## Coupons The Bookkeeper paid as the Quota closed.
var bookkeeper_paid: int = 0
## How far Famine rose as the Quota closed, including any rise cut off at the maximum.
var famine_rise: int = 0


func _init(events: Array[RunEvent]) -> void:
	for event: RunEvent in events:
		if event.type == RunEvent.Type.ROUND_SCORED:
			bookkeeper_paid = 0
			famine_rise = 0
		elif event.type == RunEvent.Type.CADRE_FIRED and event.text == BOOKKEEPER:
			bookkeeper_paid += event.value
		elif event.type == RunEvent.Type.METER_CHANGED and event.text == RunMeters.FAMINE:
			famine_rise += event.value
