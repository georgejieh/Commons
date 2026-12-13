class_name RoundEvent
extends RefCounted
## One domain event. Presentation reads these instead of reaching into a round; bots get a
## SeatView.

## What happened: round start, kitty taken, play, pass, trick won, a seat's announcement of
## few cards left, or round end.
enum Type { ROUND_STARTED, KITTY_TAKEN, PLAYED, PASSED, TRICK_WON, ANNOUNCED, ROUND_ENDED }
## How a round ended: NORMAL, SPRING (the landlord won before a peasant played) or
## ANTI_SPRING (the peasants won after the landlord played once).
enum Finish { NORMAL, SPRING, ANTI_SPRING }

## Kind of event.
var type: Type
## Seat the event is about.
var seat: int
## IDs of the cards played or taken. Empty for every other event.
var card_ids: Array[int]
## Copies of the played cards, since scoring reads their enhancements and stamps.
var cards: Array[CardInstance] = []
## The play for PLAYED; null for other events.
var pattern: Pattern
## Cards left for ANNOUNCED; a Finish for ROUND_ENDED.
var value: int


func _init(
	event_type: Type,
	event_seat: int,
	ids: Array[int] = [],
	played: Pattern = null,
	event_value: int = 0
) -> void:
	type = event_type
	seat = event_seat
	card_ids = ids
	pattern = played
	value = event_value


## Returns one stable line describing the event, for golden logs.
func describe() -> String:
	var line: String = "%s seat=%d" % [Type.keys()[type], seat]
	if not card_ids.is_empty():
		var sorted: Array[int] = card_ids.duplicate()
		sorted.sort()
		line += " cards=%s" % str(sorted)
	if pattern != null:
		line += " pattern=%s main=%d" % [Pattern.Type.keys()[pattern.type], pattern.main_rank]
		line += " chain=%d kickers=%s" % [pattern.chain_length, str(Array(pattern.kicker_ranks))]
		if not pattern.spent.is_empty():
			line += " spent=%s" % str(Array(pattern.spent))
	if type == Type.ANNOUNCED or type == Type.ROUND_ENDED:
		line += " value=%d" % value
	return line
