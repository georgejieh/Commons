class_name KeptSeat
extends RefCounted
## Reads run events and explains why the current round began without bidding: the landlord
## won the last round and keeps the seat, or the risen villager starts the boss Quota as
## landlord.

## Key (Quota and round) of the round last called out, so a rebuilt table does not repeat
## it. Cleared by forget().
static var said: String = ""

## Landlord of the current round, or Seats.NONE between rounds.
var landlord: int = Seats.NONE
var _quota: int = 0
var _round: int = 0
var _bid: bool = false
var _started: bool = false
var _player_acted: bool = false


## Reads the next event of the Set; events must arrive in order.
func read(event: RunEvent) -> void:
	match event.type:
		RunEvent.Type.SET_STARTED:
			_quota = event.value
		RunEvent.Type.DEALT:
			_round = event.value
			_bid = false
			_started = false
			landlord = Seats.NONE
		RunEvent.Type.BID:
			_bid = true
		RunEvent.Type.ROUND:
			_read_round(event.round_event)


func _read_round(event: RoundEvent) -> void:
	if event.type == RoundEvent.Type.ROUND_STARTED:
		_started = true
		_player_acted = false
		landlord = event.seat
	elif event.type == RoundEvent.Type.PLAYED or event.type == RoundEvent.Type.PASSED:
		_player_acted = _player_acted or event.seat == Seats.PLAYER


## True when the current round began with no bidding.
func kept() -> bool:
	return _started and not _bid


## True when the round began with no bidding and the player has not yet acted in it.
func fresh() -> bool:
	return kept() and not _player_acted


## Key of the current round, in the format `said` uses.
func key() -> String:
	return "%d:%d" % [_quota, _round]


## The callout's headline word.
func word() -> String:
	return tr("seat.kept.word")


## Text explaining who holds the landlord seat and why; `names` maps seat to name.
func line(names: Dictionary[int, String]) -> String:
	var name: String = names.get(landlord, "")
	if _round == 0:
		return tr("seat.risen.sub").format({"name": name})
	if landlord == Seats.PLAYER:
		return tr("seat.kept.you")
	return tr("seat.kept.sub").format({"name": name})


## Clears the round last called out, for when a run starts or is left.
static func forget() -> void:
	said = ""


## A reader that has read all of `events`.
static func of(events: Array[RunEvent]) -> KeptSeat:
	var reader: KeptSeat = KeptSeat.new()
	for event: RunEvent in events:
		reader.read(event)
	return reader
