class_name BotBudget
extends RefCounted
## Time limit for one decision. The clock is supplied by the caller; with no clock the
## budget never expires, so decisions are repeatable.

## Limit value meaning the budget never expires.
const NO_LIMIT: int = 0

var _clock: Callable
var _deadline_usec: int = NO_LIMIT


## `clock` takes no arguments and returns microseconds; `limit_usec` is the allowed time.
func _init(limit_usec: int = NO_LIMIT, clock: Callable = Callable()) -> void:
	_clock = clock
	if limit_usec != NO_LIMIT and clock.is_valid():
		_deadline_usec = clock.call() + limit_usec


## Returns a budget that never expires.
static func unlimited() -> BotBudget:
	return BotBudget.new()


## Returns true once the clock reaches the deadline; always false with no limit.
func is_expired() -> bool:
	return _deadline_usec != NO_LIMIT and _clock.call() >= _deadline_usec
