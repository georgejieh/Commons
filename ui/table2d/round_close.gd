class_name RoundClose
extends Node
## Plays out the end of a round before the next hand is dealt: holds the result for a beat,
## sweeps the last trick toward the winner and clears the audit slip. The run deals the next
## hand as soon as the round settles, so the table must not redraw the hand until then.

var _player: EventPlayer
var _pile: TrickPile
var _moments: TableMoments
var _hand_view: HandView
## Seat positions for the sweep, and the hand as the run holds it.
var _cards: TableCards
var _winner: int = Seats.NONE
var _beat: Tween = null


## Connects the sweep to the event queue, trick pile, moments, hand view and card lookup.
func setup(
	player: EventPlayer,
	pile: TrickPile,
	moments: TableMoments,
	hand_view: HandView,
	cards: TableCards
) -> void:
	_player = player
	_pile = pile
	_moments = moments
	_hand_view = hand_view
	_cards = cards
	player.closing.connect(_on_closing)
	player.played.connect(_on_played)


## Handles the player's own play. If a deal is queued the run already holds the next hand,
## so the played cards are only hidden from the fan.
func own_play(event: RoundEvent) -> void:
	if _player.deal_waiting():
		_hand_view.hide_cards(event.card_ids)
		return
	_cards.show_hand()


func _on_played(event: RunEvent) -> void:
	if event.type == RunEvent.Type.ROUND and event.round_event.type == RoundEvent.Type.ROUND_ENDED:
		_winner = event.round_event.seat
	elif event.type == RunEvent.Type.DEALT or event.type == RunEvent.Type.SET_STARTED:
		_stop()


## Holds the round's end for a beat at the table's pace, then puts it away; the deal waits
## for both.
func _on_closing() -> void:
	_stop()
	var presets: MotionPresets = UiMotion.PRESETS
	var view_time: float = presets.round_close_steps * _player.step
	var sweep_time: float = presets.sweep if not UiMotion.reduced() else 0.0
	_player.hold(view_time + sweep_time)
	_beat = create_tween()
	_beat.tween_interval(view_time)
	_beat.tween_callback(_put_away)


func _put_away() -> void:
	var sweep_target: Vector2 = _pile.global_position + _pile.size / 2.0
	if _winner != Seats.NONE:
		sweep_target = _cards.point(_winner)
	_pile.sweep(sweep_target)
	Audio.fill(AudioEvents.ROUND_NAMES[RoundEvent.Type.TRICK_WON])
	_moments.slip.clear()
	_moments.tally.clear()


func _stop() -> void:
	UiMotion.end(_beat)
	_beat = null
