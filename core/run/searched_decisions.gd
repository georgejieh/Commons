class_name SearchedDecisions
extends RefCounted
## Decides the plays of a run's searching villagers and records them. Live, a searching seat
## asks `searcher`, or searches with no limit if none is set. Each play is written to the run
## record; a replay reads them back in order and fails if one no longer fits. A decision list
## that ends inside the record's last command comes from a save made before those villagers
## played, so they decide live.

## How a searching seat's play is decided.
enum Mode {
	## Decided by the searcher, or with no limit when there is none.
	LIVE,
	## Replays the record's written decisions.
	WRITTEN,
	## Replays a record from before decisions were written, with no limit.
	UNWRITTEN,
}

## Fields of one written decision: the villager's seat and the card IDs it played (none for
## a pass).
const DECISION_FIELDS: Array[String] = ["seat", "cards"]

## Callable taking a SeatView, the legal moves, a BotTable and a BotConfig, as
## Bot.decide_play does but without a budget, and returning a BotPlay. Unset, a searching seat
## searches with no limit.
var searcher: Callable = Callable()
## Weights a searching seat uses in place of its own, so a tool can sample fewer deals; null
## uses the seat's own. The seat's config gets its own back after each decision.
var weights: BotWeights = null
## True when the game answers a searching seat's live plays from outside the loop: the loop
## then waits for the play, as it does for the player. Off for tools and tests, which call the
## searcher directly.
var answered_outside: bool = false

var _record: RunRecord
var _mode: Mode = Mode.LIVE
var _written: Array[Dictionary] = []
var _next: int = 0
## Saved commands the replay has yet to start; at 0 the last one is being replayed.
var _commands_left: int = 0
var _failed: bool = false


func _init(record: RunRecord) -> void:
	_record = record


## True when the seat's plays are searched: a searching tier that is not a scripted villager.
static func searches(config: BotConfig) -> bool:
	return config.scripted == null and config.searches()


## True when `decisions` and the `written` marker have the shape a record writes: a boolean
## marker and, if true, entries of a villager's seat and whole card IDs. A record marked
## unwritten holds none.
static func is_valid(decisions: Variant, written: Variant) -> bool:
	if not decisions is Array or not written is bool:
		return false
	var entries: Array = decisions
	if not written and not entries.is_empty():
		return false
	for entry: Variant in entries:
		if not entry is Dictionary or not _is_decision(entry):
			return false
	return true


static func _is_decision(entry: Dictionary) -> bool:
	var reading: bool = entry.has(ReadingCodec.KEY)
	if entry.size() != DECISION_FIELDS.size() + (1 if reading else 0):
		return false
	if reading and not ReadingCodec.is_valid(entry[ReadingCodec.KEY]):
		return false
	var seat: Variant = entry.get("seat")
	if not RunState.is_whole(seat) or seat < 1 or seat >= Seats.COUNT:
		return false
	if not entry.get("cards") is Array:
		return false
	for card: Variant in entry["cards"]:
		if not RunState.is_whole(card) or card < 0:
			return false
	return true


## True once a replayed decision did not fit; the loop then stops.
func failed() -> bool:
	return _failed


## Replays `written` decisions instead of searching until end_replay(), over a record of
## `commands` commands. If not `is_written`, the record replays with no limit.
func begin_replay(written: Array[Dictionary], is_written: bool, commands: int) -> void:
	_mode = Mode.WRITTEN if is_written else Mode.UNWRITTEN
	_written = written
	_next = 0
	_commands_left = commands


## Counts a saved command's replay as started.
func next_command() -> void:
	_commands_left -= 1


## Ends the replay and goes live. Returns false if it failed or left written decisions unused.
func end_replay() -> bool:
	if _mode == Mode.WRITTEN and _next != _written.size():
		_failed = true
	_mode = Mode.LIVE
	return not _failed


## True when this seat's next play comes from the record.
func replays(config: BotConfig) -> bool:
	return _mode == Mode.WRITTEN and not _past_the_record() and searches(config)


## True once the decision list has ended inside the record's last command. A save made there
## precedes the villagers' plays, which were never written, so they are decided live.
func _past_the_record() -> bool:
	return _commands_left <= 0 and _next >= _written.size()


## Applies `seat`'s next written decision to `round_state` and writes it to the new record.
## Returns false, and failed() stays true, if none is left, it is for another seat or it is
## not legal.
func replay(round_state: RoundState, seat: int) -> bool:
	if _next >= _written.size() or int(_written[_next]["seat"]) != seat:
		_failed = true
		return false
	var cards: Array[int] = []
	for card: Variant in _written[_next]["cards"]:
		cards.append(int(card))
	var action: RoundAction = RoundAction.new(seat, cards)
	action.reading = ReadingCodec.decode(_written[_next].get(ReadingCodec.KEY))
	if round_state.apply(action) != RoundState.Reason.OK:
		_failed = true
		return false
	_next += 1
	_record.decide(seat, cards, action.reading)
	return true


## Returns the seat's play: from the searcher for a live searching seat, otherwise decided
## with no limit.
func decide(view: SeatView, legal: Array[Pattern], table: BotTable, config: BotConfig) -> BotPlay:
	if not searches(config):
		return Bot.decide_play(view, legal, table, config, BotBudget.unlimited())
	var own: BotWeights = config.weights
	if weights != null:
		config.weights = weights
	var play: BotPlay
	if _live() and searcher.is_valid() and not legal.is_empty():
		play = searcher.call(view, legal, table, config)
	else:
		play = Bot.decide_play(view, legal, table, config, BotBudget.unlimited())
	config.weights = own
	return play


## True when the loop waits for this seat's play from outside: a searching seat deciding live
## with legal moves, while searches are answered outside.
func stands_for(config: BotConfig, legal: Array[Pattern]) -> bool:
	return answered_outside and searches(config) and _live() and not legal.is_empty()


## Returns the search request for a seat the loop waits on, using `weights` in place of the
## seat's own if set.
func request(
	seat: int, view: SeatView, legal: Array[Pattern], table: BotTable, config: BotConfig
) -> SearchRequest:
	var search_request: SearchRequest = SearchRequest.new(seat, view, legal, table, config)
	if weights != null:
		search_request.config.weights = weights
	return search_request


## True when a searching seat's play is decided now rather than read from the record.
func _live() -> bool:
	return _mode == Mode.LIVE or (_mode == Mode.WRITTEN and _past_the_record())


## Records the cards a searching seat played (empty for a pass), with `reading` if the cards
## can be read more than one way.
func write(seat: int, config: BotConfig, card_ids: Array[int], reading: Pattern = null) -> void:
	if searches(config):
		_record.decide(seat, card_ids, reading)
