class_name TableCards
extends RefCounted
## Lookup for cards on the table: resolves a card ID, finds where a seat's cards leave from
## or land, and redraws the hand as the run holds it. Shared by every piece that moves cards
## between the hand and the seats.

var _controller: RunController
var _hand: HandModel
var _hand_view: HandView
var _seats: Dictionary[int, SeatPanel]
var _events: EventPlayer


func _init(
	controller: RunController,
	hand: HandModel,
	hand_view: HandView,
	seats: Dictionary[int, SeatPanel],
	events: EventPlayer = null
) -> void:
	_controller = controller
	_hand = hand
	_hand_view = hand_view
	_seats = seats
	_events = events


## Returns the card with `card_id` from the shown hand, the run's hand, or the deck.
func card(card_id: int) -> CardInstance:
	for held: CardInstance in _hand.cards() + _controller.table.player_cards():
		if held.id() == card_id:
			return held
	return _controller.table.deck_card(card_id) if card_id < Deck.SIZE else null


## Returns the screen position where a seat's cards leave from or land: for the player, the
## card `card_id` in the hand, or the hand's centre if `card_id` is negative; for a villager,
## the centre of their seat.
func point(seat: int, card_id: int = -1) -> Vector2:
	if seat == Seats.PLAYER and card_id >= 0:
		return _hand_view.card_center(card_id)
	var anchor: Control = _hand_view
	if seat != Seats.PLAYER:
		anchor = _seats[seat]
	return anchor.global_position + anchor.size / 2.0


## Returns the screen centre of a seat's front card back, where a face-down card leaves a
## villager or lands with one.
func fan_point(seat: int) -> Vector2:
	if not _seats.has(seat):
		return point(seat)
	return _seats[seat].back.get_global_rect().get_center()


## Redraws the hand as the run holds it, excluding cards that queued events (kitty, debuff
## moves) will still bring to the player and including cards they will still take, so each
## card is drawn in one place. `moving` is a move under way, treated as still queued.
func show_hand(moving: RunEvent = null) -> void:
	_hand.refresh()
	var pending: Array[RunEvent] = []
	if moving != null:
		pending.append(moving)
	if _events != null:
		pending.append_array(_events.queued_in_round())
	var incoming: Array[int] = []
	var outgoing: Array[CardInstance] = []
	for event: RunEvent in pending:
		if event.type == RunEvent.Type.CARDS_PASSED and event.value == Seats.PLAYER:
			incoming.append_array(event.listed())
		elif event.type == RunEvent.Type.CARDS_PASSED and event.seat == Seats.PLAYER:
			for card_id: int in event.listed():
				var leaving: CardInstance = card(card_id)
				if leaving != null:
					outgoing.append(leaving)
		elif event.type == RunEvent.Type.ROUND and event.round_event.seat == Seats.PLAYER:
			if event.round_event.type == RoundEvent.Type.KITTY_TAKEN:
				incoming.append_array(event.round_event.card_ids)
	if not incoming.is_empty() or not outgoing.is_empty():
		_hand.stage(outgoing, incoming)
	_hand_view.show_cards()


## Handles a round event for the cards: when the player takes the kitty as landlord, marks
## those cards in the hand and on the pile until the round ends (a villager's kitty marks
## nothing), and sends a play to the pile.
func on_round(pile: TrickPile, event: RoundEvent) -> void:
	match event.type:
		RoundEvent.Type.KITTY_TAKEN:
			var player_ids: Array[int] = []
			if event.seat == Seats.PLAYER:
				player_ids = event.card_ids.duplicate()
			_mark_kitty(pile, player_ids)
		RoundEvent.Type.ROUND_ENDED:
			_mark_kitty(pile, [])
		RoundEvent.Type.PLAYED:
			show_play(pile, event)


func _mark_kitty(pile: TrickPile, ids: Array[int]) -> void:
	pile.kitty_ids = ids.duplicate()
	_hand_view.mark_kitty(ids)


## Flies a play to the pile from the seat that made it; the player's leaves from their hand.
## Only the player's cards of a wild rank land wild.
func show_play(pile: TrickPile, event: RoundEvent) -> void:
	var origins: Array[Vector2] = []
	if event.seat == Seats.PLAYER:
		for played: CardInstance in event.cards:
			origins.append(_hand_view.card_center(played.id()))
	pile.show_play(
		event.cards, point(event.seat), origins, event.pattern, event.seat == Seats.PLAYER
	)
