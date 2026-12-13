class_name DealContext
extends RefCounted
## Passed to the on-deal hook.

## The seat that took the kitty.
var landlord: int
## The deal being made, with every hand; effects may change it.
var deal: DealResult
## The deal stream, for effects that draw while dealing.
var stream: RandomStream
## The current Year, for effects that scale with the run.
var year: int


func _init(
	landlord_value: int,
	deal_value: DealResult,
	stream_value: RandomStream,
	year_value: int = 1,
) -> void:
	landlord = landlord_value
	deal = deal_value
	stream = stream_value
	year = year_value
