class_name BotPlay
extends RefCounted
## A bot's decision on its turn. A pass is a Pattern of type PASS.

## The chosen play.
var pattern: Pattern
## Which rule picked the play; NONE when none is recorded.
var rationale: BotRationale.Code


func _init(chosen: Pattern, why: BotRationale.Code = BotRationale.Code.NONE) -> void:
	pattern = chosen
	rationale = why


## Returns true when the bot passes.
func is_pass() -> bool:
	return pattern.type == Pattern.Type.PASS
