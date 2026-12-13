class_name KeptSeatCall
extends RefCounted
## Shows a banner when a round begins with no bidding: "No bidding" and who keeps the
## landlord seat and why. The event queue waits for the banner. A table opened mid-round
## shows it after the replay, unless the plot swap sheet is opening. Each round is called
## out once.

var _reader: KeptSeat = KeptSeat.new()
var _player: EventPlayer
var _callout: Callout
var _names: Dictionary[int, String] = {}
var _faces: Dictionary[int, Texture2D] = {}


## Connects to the event queue (`player`), the banner (`callout`) and the seats' names and
## faces, and listens for events.
func setup(
	player: EventPlayer,
	callout: Callout,
	names: Dictionary[int, String],
	faces: Dictionary[int, Texture2D]
) -> void:
	_player = player
	_callout = callout
	_names = names
	_faces = faces
	player.played.connect(_on_event)


## Called when the table has replayed the Set so far. `swap_waits` is true if the swap
## sheet opens now.
func after_replay(swap_waits: bool) -> void:
	if not _reader.fresh() or KeptSeat.said == _reader.key():
		return
	if swap_waits:
		KeptSeat.said = _reader.key()
		return
	_say()


func _on_event(event: RunEvent) -> void:
	_reader.read(event)
	var round_event: RoundEvent = event.round_event
	if round_event == null or round_event.type != RoundEvent.Type.ROUND_STARTED:
		return
	if _player.flushing or not _reader.kept() or KeptSeat.said == _reader.key():
		return
	_say()


func _say() -> void:
	KeptSeat.said = _reader.key()
	var seat: int = _reader.landlord
	var line: String = _reader.line(_names)
	var seconds: float = _callout.shout(
		_reader.word(),
		Callout.Tier.CUT_IN,
		ScreenKit.RED,
		line,
		_faces.get(seat),
		seat != Seats.RIGHT
	)
	_player.hold(seconds)
