extends WalkBase
## The landlord's kitty cards in the hand with the ledger's oxblood tab tucked behind each
## (KittyTab), staged as the landlord's table since the walk may sit as a peasant: the line
## over the hand says landlord, neither villager wears the placard, the Work Points book
## sets the player under LANDLORD and the villagers under the Commons with no play yet, as
## a round stands when the landlord has just taken the kitty, the hand holds twenty
## cards with the round's kitty in it, and three of them carry the tab, two neighbours in
## the fan (the fullest state); then one of them picked, raised with its tab. When the
## player truly holds the seat, the round's own kitty is marked. The walk's second pass
## takes the same frames at the largest text size. The hand, the line, the cards and the
## book are set back as the run has them after.
## Development only; tools/ never ships.

## Where along the fan the lone marked card stands when the round gives none: early.
const LONE: float = 0.2
## Where along the fan the two neighbours stand when the round gives none: past the middle.
const PAIR: float = 0.6
## The most cards a landlord holds once the kitty is taken.
const LANDLORD_HAND: int = 20


## The landlord's hand with three marked cards, then one picked, then the table as it was.
func frames(table: Node) -> void:
	var hand: Object = member(table, "hand_view")
	var real: Array[int] = []
	real.assign(member(hand, "kitty_ids"))
	var model: Object = app.get("hand")
	var landlord: int = _loop().state.landlord_seat
	var ledger: Object = member(table, "ledger")
	var books: Array = [member(ledger, "_totals"), member(ledger, "_texts")]
	if real.is_empty():
		_stage_landlord(table, model, hand)
	var views: Array = hand.call("views")
	if views.size() != LANDLORD_HAND:
		_fail("THE KITTY'S HAND HOLDS %d CARDS, NOT %d" % [views.size(), LANDLORD_HAND])
	var marking: Array[int] = real.duplicate()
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
	model.call("refresh")
	hand.call("show_cards")
	hand.call("mark_kitty", real)
	var row_of_seats: Object = member(table, "seat_row")
	row_of_seats.call("refresh", _controller(), member(table, "moments"))
	invoke(table, "_show_you", [landlord])
	if real.is_empty():
		ledger.call("start_round", landlord)
		assign(ledger, "_totals", books[0])
		assign(ledger, "_texts", books[1])
		invoke(ledger, "_show")
	await _frames(4)


## The table as the landlord's: the line over the hand says landlord, both villagers are
## peasants with no placard, the book sets the player under LANDLORD and the villagers
## under the Commons with nothing played yet (fix 19: it still listed Wang as landlord with
## a play of 476), and the hand holds the round's kitty beside its own cards.
func _stage_landlord(table: Node, model: Object, hand: Object) -> void:
	invoke(table, "_show_you", [Seats.PLAYER])
	var ledger: Object = member(table, "ledger")
	ledger.call("start_round", Seats.PLAYER)
	var seats: Dictionary = member(table, "seats")
	for seat: int in seats:
		var panel: Object = seats[seat]
		panel.call("set_role", false, false)
	var cards: Array[CardInstance] = []
	cards.assign(member(model, "_cards"))
	var table_view: Object = view(_controller(), "table")
	for card_id: int in _round_kitty():
		if cards.size() < LANDLORD_HAND:
			cards.append(table_view.call("deck_card", card_id))
	assign(model, "_cards", cards)
	hand.call("show_cards")


## The kitty's card IDs as the round's KITTY_TAKEN named them, or none.
func _round_kitty() -> Array[int]:
	var events: Array[RunEvent] = _loop().events()
	for index: int in range(events.size() - 1, -1, -1):
		var played: RoundEvent = events[index].round_event
		if played != null and played.type == RoundEvent.Type.KITTY_TAKEN:
			return played.card_ids.duplicate()
	return []


## Three of the player's own cards to mark: one early in the fan and two neighbours past
## its middle, each one the run deals the player, so picking one is a real choice.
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


## The first index from start on where run cards in a row are the player's own, or -1.
func _own_from(views: Array, start: int, run: int) -> int:
	for index: int in range(start, views.size() - run + 1):
		var own: bool = true
		for step: int in run:
			own = own and _held(_id_at(views, index + step))
		if own:
			return index
	return -1


## The card ID of the view at index in views.
func _id_at(views: Array, index: int) -> int:
	var card_view: Object = views[index]
	return int(card_view.get("card_id"))


## True when the run itself deals card_id to the player, not the staging.
func _held(card_id: int) -> bool:
	var table_view: Object = view(_controller(), "table")
	for card: CardInstance in table_view.call("player_cards"):
		if card.id() == card_id:
			return true
	return false


## The marked card picked, raised with its tab behind it, then put down again.
func _picked_frame(marked: Control) -> void:
	var model: Object = app.get("hand")
	var id: int = int(marked.get("card_id"))
	model.call("select_only", [id] as Array[int])
	await _frames(40)
	_expect(bool(marked.call("shows_kitty")), "THE PICKED KITTY CARD LOST ITS TAB")
	await _shot("table_kitty_picked")
	model.call("clear")
	await _frames(20)
