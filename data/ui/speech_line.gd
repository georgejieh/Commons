class_name SpeechLine
extends Resource
## One line a villager can say at the table: the event that prompts it, its string key, an
## optional mood that shapes the voice, and an optional condition it is said under.

## The event that prompts it, one of `SpeechBook.EVENTS`.
@export var event: String = ""
## String key of the line.
@export var text_key: String = ""
## Empty for no mood; otherwise a key of `VoiceTiming.moods`.
@export var mood: String = ""
## Empty for a line said at any time; otherwise one of `SpeechRules.order`. The line is said
## only while that condition holds for the villager, as `TableSpeech` picks it.
@export var condition: String = ""
