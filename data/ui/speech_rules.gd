class_name SpeechRules
extends Resource
## How the table picks a villager's lines by condition (`SpeechLine.condition`): every
## condition, their priority order, which are said once per occurrence, and the share of lines
## a lasting condition takes. `SpeechConditions` decides what holds; `TableSpeech` picks.

## Every condition a line can name, highest priority first: this round's happenings, then this
## Set's, then the household's state, then what the family remembers across runs.
@export var order: Array[String] = []
## Conditions said once each time they happen; the rest last while they hold.
@export var once: Array[String] = []
## Share of a villager's lines (0 to 1) drawn from a lasting condition while it holds.
@export_range(0.0, 1.0) var share: float = 0.5
## Consecutive rounds the player must have held the landlord seat for "seat_kept" to hold.
@export var kept_rounds: int = 3


## Returns true when a line may name `condition`: none, or one of `order`.
func knows(condition: String) -> bool:
	return condition.is_empty() or order.has(condition)


## Returns true when `condition` is said once each time it happens.
func is_once(condition: String) -> bool:
	return once.has(condition)
