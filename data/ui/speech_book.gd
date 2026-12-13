class_name SpeechBook
extends Resource
## Every table speech line, by event. The table picks one line per event using a salt, so the
## same salt always gives the same line. Slogan-mood lines and lines with a condition are never
## picked as ordinary lines: dread says the slogans, and conditioned lines are said only while
## their condition holds (`SpeechRules`).

## The events a line can answer.
const EVENTS: Array[String] = [
	"call", "grab", "no_call", "pass", "cards_left", "bomb", "won", "lost"
]
## The mood of a line that the board's dread says in place of an ordinary one.
const SLOGAN: String = "slogan"

## Every line.
@export var lines: Array[SpeechLine] = []


## Returns the ordinary lines for `event`: no slogans and no condition.
func lines_for(event: String) -> Array[SpeechLine]:
	return _lines(event, false, "")


## Returns the slogans said for `event` in place of an ordinary line.
func slogans_for(event: String) -> Array[SpeechLine]:
	return _lines(event, true, "")


## Returns the lines for `event` said only while `condition` holds.
func conditioned(event: String, condition: String) -> Array[SpeechLine]:
	if condition.is_empty():
		return []
	return _lines(event, false, condition)


## Returns one line for `event` chosen by `salt`, or null when there is none.
func pick(event: String, salt: int) -> SpeechLine:
	var found: Array[SpeechLine] = lines_for(event)
	if found.is_empty():
		return null
	return found[posmod(salt, found.size())]


func _lines(event: String, slogans: bool, condition: String) -> Array[SpeechLine]:
	var found: Array[SpeechLine] = []
	for line: SpeechLine in lines:
		if line.event == event and (line.mood == SLOGAN) == slogans and line.condition == condition:
			found.append(line)
	return found
