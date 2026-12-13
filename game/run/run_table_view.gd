class_name RunTableView
extends RefCounted
## Read-only view of the round in play for the player: their seat, cards, rules, legal moves,
## readings and play previews. Every card and list is a copy. RunController builds it for
## each run as controller.table.

var _loop: RunLoop


func _init(loop: RunLoop) -> void:
	_loop = loop


## The player's seat view of the current round, or null between rounds.
func seat_view() -> SeatView:
	return _loop.player_view()


## Copies of the player's cards.
func player_cards() -> Array[CardInstance]:
	return _loop.player_cards()


## The deck card in `slot` as dealt this round, with its saved marks. For views that hold
## only a card's ID, such as the kitty.
func deck_card(slot: int) -> CardInstance:
	var card: CardInstance = _loop.state.deck.card(slot)
	var marked: Array[CardInstance] = [card]
	_loop.state.card_marks.apply(marked)
	return card


## Names of the cards the deal set aside face up, joined with commas, or "" if none.
func set_aside_names() -> String:
	var names: PackedStringArray = []
	for card: CardInstance in _loop.set_aside_cards():
		names.append(CardName.of(card))
	return ", ".join(names)


## The rules and rank order the player plays under.
func player_table() -> BotTable:
	return _loop.seat_table(RunLoop.PLAYER)


## True while a bomb may hold five or more cards (Industrialization).
func big_bombs() -> bool:
	return player_table().rules.five_plus_is_bomb()


## True while the villagers see the player's hand (Glass Walls).
func hand_shown() -> bool:
	return _loop.round_state() != null and player_table().rules.hand_shown()


## The currently wild ranks in the order drawn. They are always the player's.
func wild_ranks() -> Array[int]:
	return _loop.state.wild_ranks.duplicate()


## The seat that has called or grabbed the landlord role in the current bidding, or
## Seats.NONE if nobody has or no bidding is under way.
func bid_holder() -> int:
	return _loop.bid_holder()


## The most cards the player may swap this round.
func swap_limit() -> int:
	return _loop.swap_limit()


## The legal moves when the player must play, else none.
func legal_moves() -> Array[Pattern]:
	if _loop.awaiting() != RunLoop.Awaiting.PLAYER_PLAY:
		return []
	return _loop.round_state().legal_moves()


## Every pattern the chosen cards can be played as now, strongest first. More than one only
## with a wild card; empty if no legal play exists or between rounds.
func readings_for(card_ids: Array[int]) -> Array[Pattern]:
	var none: Array[Pattern] = []
	if _loop.round_state() == null:
		return none
	var play_reading: PlayReading = _loop.round_state().read_play(
		RunLoop.PLAYER, card_ids.duplicate()
	)
	var result: Array[Pattern] = []
	for reading: Pattern in play_reading.readings:
		result.append(reading.copy())
	return result


## The player's card IDs that form `pattern`, chosen by the round's fixed selection policy.
func card_ids_for(pattern: Pattern) -> Array[int]:
	return _loop.round_state().action_for(pattern).card_ids.duplicate()


## Previews how the chosen cards read and score, as `reading` if given, or null between
## rounds. Changes no state.
func preview_play(card_ids: Array[int], reading: Pattern = null) -> PlayPreview:
	if _loop.round_state() == null:
		return null
	var wanted_reading: Pattern = null if reading == null else reading.copy()
	return _loop.preview_play(card_ids.duplicate(), wanted_reading)


## String-table key for why the player may not pass (Night Shift), or "" if they may.
func pass_refusal() -> String:
	if _loop.awaiting() != RunLoop.Awaiting.PLAYER_PLAY:
		return ""
	var reason: RoundState.Reason = _loop.round_state().pass_reason()
	return "table.must_play" if reason == RoundState.Reason.MUST_PLAY else ""
