class_name SpeechRules
extends Resource
## How the table picks a villager's lines for what holds for it (SpeechLine.condition):
## every condition there is, in the order one goes before another when several hold, which
## of them are said once for each time they happen, and the share of a villager's lines a
## condition that lasts takes. SpeechConditions says what holds; TableSpeech picks.

## Every condition a line can name, first first: this round's happenings, then this Set's,
## then the household's state, then what the family remembers across runs.
@export var order: Array[String] = []
## The conditions said once each time they happen; the rest last while they hold.
@export var once: Array[String] = []
## The share of a villager's lines, 0 to 1, drawn from a lasting condition while it holds.
@export_range(0.0, 1.0) var share: float = 0.5
## The rounds running the player has held the landlord seat from which "seat_kept" holds.
@export var kept_rounds: int = 3


## True when a line may name condition: none, or one of order.
func knows(condition: String) -> bool:
	return condition.is_empty() or order.has(condition)


## True when condition is said once each time it happens.
func is_once(condition: String) -> bool:
	return once.has(condition)
