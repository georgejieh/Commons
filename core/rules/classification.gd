class_name Classification
extends RefCounted
## Result of classifying cards: a Pattern, or null with a reason code.

## Why the cards are no play, or OK when they are one.
enum Reason {
	OK,
	EMPTY,
	UNKNOWN_SHAPE,
	CHAIN_TOO_SHORT,
	UNCHAINABLE_RANK,
	BAD_KICKERS,
	BAD_WINGS,
	ROCKET_AS_KICKER,
}

## The play the cards form, or null when reason is not OK.
var pattern: Pattern
## OK, or why the cards make no legal play.
var reason: Reason


func _init(result_pattern: Pattern, result_reason: Reason) -> void:
	pattern = result_pattern
	reason = result_reason


## Returns true when the cards form a legal play.
func is_valid() -> bool:
	return reason == Reason.OK
