class_name HandModel
extends RefCounted
## The player's hand as the table views see it: the selection, how it reads and scores,
## and the hint's play. Selection is local; playing it goes through RunController.

## Emitted after the hand, the selection or the hint's reading changes.
signal changed

## Label key while no card is selected.
const KEY_SELECT: String = "hand.reason.select"
## Label key while the selection has no reading yet, or it is not the player's turn.
const KEY_WAIT: String = "hand.reason.wait"
## Label key for a selection that forms a play but does not beat the play on the table.
const KEY_DOES_NOT_BEAT: String = "hand.reason.does_not_beat"
## Label key for a selection that does not beat the play on the table because a debuff
## folds two ranks into one.
const KEY_DOES_NOT_BEAT_FOLDED: String = "hand.reason.does_not_beat_folded"
## Prefix of the label key for a selection that is not a play; the reason name follows.
const KEY_INVALID_PREFIX: String = "hand.reason."
## Prefix of the label key for a selection that forms a play; the pattern name follows.
const KEY_PATTERN_PREFIX: String = "pattern."

var _controller: RunController
var _cards: Array[CardInstance] = []
var _selected: Dictionary[int, bool] = {}
var _preview: PlayPreview = null
# The last hint's play and cards, so Play uses the hint's reading while the selection is
# still the hint's.
var _hint: Pattern = null
var _hint_ids: Array[int] = []
var _hint_turn: int = -1
# The bot whose play the hint offers and whose grouping orders the hand.
var _hinter: BotConfig = BotConfig.new(BotConfig.DEFAULT_WEIGHTS, BotConfig.Tier.MEDIUM)


## Returns the rank that `rank` folds into under `mapping` when a debuff ranks it as another
## (a 2 ranking as a 3), or -1 when it ranks as itself. A pure reordering folds nothing.
static func fold(rank: int, mapping: PackedByteArray) -> int:
	if rank >= mapping.size() or mapping[rank] == rank:
		return -1
	for other: int in mapping.size():
		if other != rank and mapping[other] == mapping[rank]:
			return other
	return -1


func _init(controller: RunController) -> void:
	_controller = controller


## Reloads the player's cards, keeping the selection of cards still held.
func refresh() -> void:
	_cards = _controller.table.player_cards()
	var held: Dictionary[int, bool] = {}
	for card: CardInstance in _cards:
		if _selected.has(card.id()):
			held[card.id()] = true
	_selected = held
	_update()


## Shows the hand as the table's animation still sees it, behind the run: without the card
## ids in `away` (not yet arrived) and with the cards in `kept` (not yet gone). The next
## refresh() reloads the run's hand.
func stage(kept: Array[CardInstance], away: Array[int]) -> void:
	var shown: Array[CardInstance] = []
	for card: CardInstance in _cards + kept:
		if not away.has(card.id()) and not shown.has(card):
			shown.append(card)
	_cards = shown
	for card_id: int in _selected.keys():
		if not _holds(card_id):
			_selected.erase(card_id)
	_update()


## Returns the player's cards in hand order, as of the last refresh.
func cards() -> Array[CardInstance]:
	return _cards


## True when the card `card_id` is selected.
func is_selected(card_id: int) -> bool:
	return _selected.has(card_id)


## Flips the selection of card `card_id`.
func toggle(card_id: int) -> void:
	set_selected(card_id, not _selected.has(card_id))


## Selects or unselects card `card_id`; a card not in the hand is ignored.
func set_selected(card_id: int, should_select: bool) -> void:
	if not _holds(card_id) or _selected.has(card_id) == should_select:
		return
	if should_select:
		_selected[card_id] = true
	else:
		_selected.erase(card_id)
	_update()


## Unselects every card.
func clear() -> void:
	if _selected.is_empty():
		return
	_selected.clear()
	_update()


## Returns the selected card ids in hand order.
func selected_ids() -> Array[int]:
	var ids: Array[int] = []
	for card: CardInstance in _cards:
		if _selected.has(card.id()):
			ids.append(card.id())
	return ids


## True when the selection is a play the player may make now.
func can_play() -> bool:
	return _preview != null and _preview.can_play()


## True when it is the player's turn and there is a play on the table to pass.
func can_pass() -> bool:
	var view: SeatView = _controller.table.seat_view()
	return (
		_controller.awaiting() == RunLoop.Awaiting.PLAYER_PLAY
		and view != null
		and view.public.current_play != null
	)


## Returns the label key: the pattern's when the selection forms one, else the reason Play
## is disabled.
func label_key() -> String:
	if _selected.is_empty():
		return KEY_SELECT
	if _preview == null:
		return KEY_WAIT
	var reading: PlayReading = _preview.reading
	if reading.pattern == null or reading.reason != RoundState.Reason.OK:
		return _refusal_key(reading)
	var type_name: String = Pattern.Type.keys()[reading.pattern.type]
	return KEY_PATTERN_PREFIX + type_name.to_lower()


## Returns how the selection reads and scores, or null when nothing is selected.
func preview() -> PlayPreview:
	return _preview


## Returns the rank each rank counts as after any Cadre or debuff, indexed by rank. Call it
## once per sort, not once per card.
func rank_map() -> PackedByteArray:
	return _controller.table.player_table().rank_map


## Selects the hint's play and remembers its reading. Returns its card ids, empty when the
## hint is to pass.
func take_hint() -> Array[int]:
	var play: Pattern = _suggested_play()
	_hint = play
	_hint_ids.clear()
	if play != null:
		_hint_ids = _controller.table.card_ids_for(play)
		_hint_ids.sort()
		_hint_turn = _plays_so_far()
	select_only(_hint_ids)
	return _hint_ids.duplicate()


## Returns the last hint's reading while the selection is still its cards on the same turn,
## else null.
func hint_reading() -> Pattern:
	if _hint == null or _hint_turn != _plays_so_far():
		return null
	var ids: Array[int] = selected_ids()
	ids.sort()
	return _hint if ids == _hint_ids else null


## Selects exactly the cards in `ids`.
func select_only(ids: Array[int]) -> void:
	_selected.clear()
	for card_id: int in ids:
		if _holds(card_id):
			_selected[card_id] = true
	_update()


## Returns the cards in suggested play order: the hand split into its fewest plays with
## each group's cards together, then the leftovers lowest rank first.
func grouped_cards() -> Array[CardInstance]:
	var counts: PackedByteArray = PackedByteArray()
	counts.resize(Ranks.COUNT)
	var left: Array[CardInstance] = _cards.duplicate()
	left.sort_custom(
		func(a: CardInstance, b: CardInstance) -> bool: return a.base_rank() < b.base_rank()
	)
	for card: CardInstance in left:
		counts[card.base_rank()] += 1
	var ordered: Array[CardInstance] = []
	for group: Pattern in Bot.suggest_groups(counts, _controller.table.player_table(), _hinter):
		var needed: PackedByteArray = group.spent_counts()
		for card: CardInstance in left.duplicate():
			if needed[card.base_rank()] > 0:
				needed[card.base_rank()] -= 1
				ordered.append(card)
				left.erase(card)
	ordered.append_array(left)
	return ordered


# The play a Medium bot would make now, or null for a pass or when it is not the player's turn.
func _suggested_play() -> Pattern:
	var view: SeatView = _controller.table.seat_view()
	var legal: Array[Pattern] = _controller.table.legal_moves()
	if view == null or legal.is_empty():
		return null
	var play: BotPlay = Bot.decide_play(
		view, legal, _controller.table.player_table(), _hinter, BotBudget.unlimited()
	)
	return null if play.is_pass() else play.pattern


# Number of plays and passes so far this round; changes on every turn.
func _plays_so_far() -> int:
	var view: SeatView = _controller.table.seat_view()
	return -1 if view == null else view.public.history.size()


# Label key for why a selection cannot be played. Cards that no longer read, such as cards
# just played, give KEY_WAIT.
func _refusal_key(reading: PlayReading) -> String:
	if reading.pattern != null:
		if reading.reason != RoundState.Reason.DOES_NOT_BEAT:
			return KEY_WAIT
		return KEY_DOES_NOT_BEAT_FOLDED if _any_folded() else KEY_DOES_NOT_BEAT
	if reading.invalid_reason == Classification.Reason.OK:
		return KEY_WAIT
	return HandModel._invalid_key(reading.invalid_reason)


## Returns every label key that gives a reason the selection cannot be played.
static func reason_keys() -> Array[String]:
	var keys: Array[String] = [KEY_SELECT, KEY_WAIT, KEY_DOES_NOT_BEAT, KEY_DOES_NOT_BEAT_FOLDED]
	for reason: int in Classification.Reason.values():
		if reason != Classification.Reason.OK:
			keys.append(HandModel._invalid_key(reason))
	return keys


# Label key for a selection that is not a play, for `reason`.
static func _invalid_key(reason: int) -> String:
	return KEY_INVALID_PREFIX + String(Classification.Reason.keys()[reason]).to_lower()


func _any_folded() -> bool:
	var map: PackedByteArray = rank_map()
	for card: CardInstance in _cards:
		if _selected.has(card.id()) and HandModel.fold(card.base_rank(), map) >= 0:
			return true
	return false


func _holds(card_id: int) -> bool:
	return _cards.any(func(card: CardInstance) -> bool: return card.id() == card_id)


func _update() -> void:
	_preview = null
	if not _selected.is_empty() and _controller.table.seat_view() != null:
		_preview = _controller.table.preview_play(selected_ids(), hint_reading())
	changed.emit()
