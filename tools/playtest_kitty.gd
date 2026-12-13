extends WalkBase
## Playtest frames of the landlord's kitty cards in the hand with their KittyTab. The table is
## staged as the landlord's, a tabbed card is picked and raised, and the state is restored.

## Position along the fan (0 to 1) of the lone marked card when the round gives none.
const LONE: float = 0.2
## Position along the fan (0 to 1) of the two neighbouring marked cards when the round gives none.
const PAIR: float = 0.6
## Number of cards a landlord holds once the kitty is taken.
const LANDLORD_HAND: int = 20


## Takes frames of the landlord's hand with three marked cards, then one picked, then restores
## the table.
func frames(table: Node) -> void:
	var hand: Object = member(table, "hand_view")
	var real_kitty_ids: Array[int] = []
	real_kitty_ids.assign(member(hand, "kitty_ids"))
	var hand_model: Object = app.get("hand")
	var landlord: int = _loop().state.landlord_seat
	var ledger: Object = member(table, "ledger")
	var ledger_books: Array = [member(ledger, "_totals"), member(ledger, "_texts")]
	if real_kitty_ids.is_empty():
		_stage_landlord(table, hand_model, hand)
	var views: Array = hand.call("views")
	if views.size() != LANDLORD_HAND:
		_fail("THE KITTY'S HAND HOLDS %d CARDS, NOT %d" % [views.size(), LANDLORD_HAND])
	var marking: Array[int] = real_kitty_ids.duplicate()
	if marking.is_empty():
		marking = _spread(views)
	hand.call("mark_kitty", marking)
	await _frames(10)
	await _shot("table_kitty_hand")
	var marked: Control = null
	for card_view: Control in views:
		if bool(card_view.call("shows_kitty")) and _held(int(card_view.get("card_id"))):
			marked = card_view
			break
	_expect(marked != null, "NO CARD IN THE HAND SHOWS THE KITTY'S TAB")
	if marked != null:
		await _picked_frame(marked)
	await _mouse_move(Vector2(60, 1040), 0)
	hand_model.call("refresh")
	hand.call("show_cards")
	hand.call("mark_kitty", real_kitty_ids)
	var row_of_seats: Object = member(table, "seat_row")
	row_of_seats.call("refresh", _controller(), member(table, "moments"))
	invoke(table, "_show_you", [landlord])
	if real_kitty_ids.is_empty():
		ledger.call("start_round", landlord)
		assign(ledger, "_totals", ledger_books[0])
		assign(ledger, "_texts", ledger_books[1])
		invoke(ledger, "_show")
	await _frames(4)


## Stages the table as the landlord's: the line over the hand says landlord, both villagers are
## peasants without a placard, the book lists the player under LANDLORD and the villagers under
## the Commons with nothing played, and the hand holds the round's kitty with its own cards.
func _stage_landlord(table: Node, hand_model: Object, hand: Object) -> void:
	invoke(table, "_show_you", [Seats.PLAYER])
	var ledger: Object = member(table, "ledger")
	ledger.call("start_round", Seats.PLAYER)
	var seats: Dictionary = member(table, "seats")
	for seat: int in seats:
		var panel: Object = seats[seat]
		panel.call("set_role", false, false)
	var cards: Array[CardInstance] = []
	cards.assign(member(hand_model, "_cards"))
	var table_view: Object = view(_controller(), "table")
	for card_id: int in _round_kitty():
		if cards.size() < LANDLORD_HAND:
			cards.append(table_view.call("deck_card", card_id))
	assign(hand_model, "_cards", cards)
	hand.call("show_cards")


## Returns the card IDs in the round's KITTY_TAKEN event, or none.
func _round_kitty() -> Array[int]:
	var events: Array[RunEvent] = _loop().events()
	for index: int in range(events.size() - 1, -1, -1):
		var played: RoundEvent = events[index].round_event
		if played != null and played.type == RoundEvent.Type.KITTY_TAKEN:
			return played.card_ids.duplicate()
	return []


## Returns the IDs of three of the player's own cards to mark: one early in the fan and two
## neighbours past its middle. They are cards the run dealt, so picking one is a real choice.
func _spread(views: Array) -> Array[int]:
	var marking: Array[int] = []
	var lone: int = _own_from(views, roundi(LONE * (views.size() - 1)), 1)
	if lone >= 0:
		marking.append(_id_at(views, lone))
	var pair: int = _own_from(views, roundi(PAIR * (views.size() - 1)), 2)
	if pair >= 0:
		marking.append(_id_at(views, pair))
		marking.append(_id_at(views, pair + 1))
	return marking


## Returns the first index from `start` where `length` consecutive cards are the player's own,
## or -1.
func _own_from(views: Array, start: int, length: int) -> int:
	for index: int in range(start, views.size() - length + 1):
		var is_own: bool = true
		for step: int in length:
			is_own = is_own and _held(_id_at(views, index + step))
		if is_own:
			return index
	return -1


## Returns the card ID of the view at `index`.
func _id_at(views: Array, index: int) -> int:
	var card_view: Object = views[index]
	return int(card_view.get("card_id"))


## Returns true when the run itself dealt `card_id` to the player, not the staging.
func _held(card_id: int) -> bool:
	var table_view: Object = view(_controller(), "table")
	for card: CardInstance in table_view.call("player_cards"):
		if card.id() == card_id:
			return true
	return false


## Picks the marked card, takes a frame with it raised and its tab behind it, then deselects.
func _picked_frame(marked: Control) -> void:
	var model: Object = app.get("hand")
	var card_id: int = int(marked.get("card_id"))
	model.call("select_only", [card_id] as Array[int])
	await _frames(40)
	_expect(bool(marked.call("shows_kitty")), "THE PICKED KITTY CARD LOST ITS TAB")
	await _shot("table_kitty_picked")
	model.call("clear")
	await _frames(20)
