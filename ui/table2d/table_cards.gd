class_name TableCards
extends RefCounted
## The cards at the table as its moments move them: which card an ID names, where a seat's
## cards leave from or land, and the hand put back as the run holds it, less what the
## table has yet to show coming into it. The table makes one and hands it to every piece
## that moves cards between the hand and the seats.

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


## A card's face: in the hand as shown, in the hand as the run holds it, or from the deck.
func card(card_id: int) -> CardInstance:
	for held: CardInstance in _hand.cards() + _controller.table.player_cards():
		if held.id() == card_id:
			return held
	return _controller.table.deck_card(card_id) if card_id < Deck.SIZE else null


## Where a seat's cards leave from or land, on screen: for the player, the card card_id in
## the hand, or the hand's middle when card_id is negative; for a villager, their seat's
## middle.
func point(seat: int, card_id: int = -1) -> Vector2:
	if seat == Seats.PLAYER and card_id >= 0:
		return _hand_view.card_center(card_id)
	var at: Control = _hand_view
	if seat != Seats.PLAYER:
		at = _seats[seat]
	return at.global_position + at.size / 2.0


## Where a seat's fan of backs stands on screen, its front back's middle: where a
## face-down card leaves a villager or lands with one.
func fan_point(seat: int) -> Vector2:
	if not _seats.has(seat):
		return point(seat)
	return _seats[seat].back.get_global_rect().get_center()


## Puts the hand back as the run holds it, as far as the table has played it: a card the
## round's queued kitty or a debuff's queued move brings to the player is not in it yet, and
## one a queued move takes from them still is, so a card is drawn in one place (fix 20).
## moving is a move under way, counted as still to come.
func show_hand(moving: RunEvent = null) -> void:
	_hand.refresh()
	var pending: Array[RunEvent] = []
	if moving != null:
		pending.append(moving)
	if _events != null:
		pending.append_array(_events.queued_in_round())
	var away: Array[int] = []
	var kept: Array[CardInstance] = []
	for event: RunEvent in pending:
		if event.type == RunEvent.Type.CARDS_PASSED and event.value == Seats.PLAYER:
			away.append_array(event.listed())
		elif event.type == RunEvent.Type.CARDS_PASSED and event.seat == Seats.PLAYER:
			for card_id: int in event.listed():
				var leaving: CardInstance = card(card_id)
				if leaving != null:
					kept.append(leaving)
		elif event.type == RunEvent.Type.ROUND and event.round_event.seat == Seats.PLAYER:
			if event.round_event.type == RoundEvent.Type.KITTY_TAKEN:
				away.append_array(event.round_event.card_ids)
	if not away.is_empty() or not kept.is_empty():
		_hand.stage(kept, away)
	_hand_view.show_cards()


## Follows a round's events for the cards on the table: once you take the kitty as landlord
## its cards in your hand and on the pile have their corner turned down, until the round
## ends, from the IDs the KITTY_TAKEN event names, which the whole table saw; a villager
## landlord's kitty marks nothing. A play flies to the pile.
func on_round(pile: TrickPile, event: RoundEvent) -> void:
	match event.type:
		RoundEvent.Type.KITTY_TAKEN:
			var yours: Array[int] = []
			if event.seat == Seats.PLAYER:
				yours = event.card_ids.duplicate()
			_mark_kitty(pile, yours)
		RoundEvent.Type.ROUND_ENDED:
			_mark_kitty(pile, [])
		RoundEvent.Type.PLAYED:
			show_play(pile, event)


func _mark_kitty(pile: TrickPile, ids: Array[int]) -> void:
	pile.kitty_ids = ids.duplicate()
	_hand_view.mark_kitty(ids)


## A play flies to the pile from the seat that made it; yours leaves from your hand. Only
## your cards of a wild rank land wild: the ranks are yours alone (ADR 0039).
func show_play(pile: TrickPile, event: RoundEvent) -> void:
	var origins: Array[Vector2] = []
	if event.seat == Seats.PLAYER:
		for played: CardInstance in event.cards:
			origins.append(_hand_view.card_center(played.id()))
	pile.show_play(
		event.cards, point(event.seat), origins, event.pattern, event.seat == Seats.PLAYER
	)
