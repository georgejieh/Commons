class_name MeterContext
extends RefCounted
## Passed to the meter change hook.

## ID of the meter that is changing.
var meter: String
## The change; hooks may modify it.
var delta: int


func _init(
	meter_value: String,
	delta_value: int,
) -> void:
	meter = meter_value
	delta = delta_value
