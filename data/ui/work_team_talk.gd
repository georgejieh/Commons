class_name WorkTeamTalk
extends Resource
## What villagers say about the work team's visit, in a run that began with an entry in the
## family's file. Each time a villager would say a line for `event`, the table draws from its
## own seeded stream and, with probability `chance`, says one of these instead. A run with no
## entry draws nothing.

## The speech event these lines replace, one of `SpeechBook.EVENTS`.
@export var event: String = "pass"
## Probability (0 to 1) that a line for `event` is one of these instead.
@export_range(0.0, 1.0) var chance: float = 0.04
## Name the table's stream is seeded under, formatted with the Year and the Quota.
@export var stream: String = "work_team:%d:%d"
## Every line.
@export var lines: Array[SpeechLine] = []
