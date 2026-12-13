class_name Rollout
extends RefCounted
## Plays one sampled deal to the end on per-rank count vectors, using the same bot policy at
## every seat under that seat's own rules and order. A simplified model of a round, for search.

var _hands: Array[PackedByteArray]
var _landlord: int
var _turn: int
var _current: Pattern
var _owner: int
var _passes: int
var _table: BotTable
var _config: BotConfig
# The round's per-rank card counts as the searching seat knows them; every simulated seat
# view carries them.
var _deck_counts: PackedByteArray
var _bombed: bool
# Each seat's table (index seat before a bomb, COUNT + seat after), built when the seat
# first decides, with a decomposer per table whose memo is shared for the whole rollout.
var _tables: Array[BotTable] = []
var _decomposers: Array[HandDecomposer] = []


func _init(
	hands: Array[PackedByteArray],
	landlord: int,
	turn: int,
	current_play: Pattern,
	trick_owner: int,
	passes: int,
	table: BotTable,
	config: BotConfig,
	deck_counts: PackedByteArray
) -> void:
	_hands = hands
	_landlord = landlord
	_turn = turn
	_current = current_play
	_owner = trick_owner
	_passes = passes
	_table = table
	_config = config
	_deck_counts = deck_counts
	_bombed = table.bombed
	_tables.resize(Seats.COUNT * 2)
	_decomposers.resize(Seats.COUNT * 2)


## Applies `move` for the seat to act; a pass pattern passes.
func step(move: Pattern) -> void:
	if move.type == Pattern.Type.PASS:
		_passes += 1
		if _passes == RoundState.PASSES_TO_RESET:
			_current = null
			_passes = 0
			_bombed = false
	else:
		var used: PackedByteArray = move.spent_counts()
		for rank: int in Ranks.COUNT:
			_hands[_turn][rank] -= used[rank]
		_current = move
		_owner = _turn
		_passes = 0
		if move.type == Pattern.Type.BOMB and not _bombed:
			# The round rekeys the play on the table once its trick has a bomb.
			_bombed = true
			_current = move.rekeyed(_seat_table(_turn).standing[move.main_rank])
	_turn = Seats.next(_turn)


## Plays up to `step_limit` moves and returns the seat that went out, or Seats.NONE if the
## limit or `stop` ran out. The result is meaningless once `stop` expires.
func play_out(step_limit: int, stop: BotBudget = null) -> int:
	for _step: int in step_limit:
		var winner: int = _finished()
		if winner != Seats.NONE:
			return winner
		if stop != null and stop.is_expired():
			return Seats.NONE
		step(_decide())
	return _finished()


func _finished() -> int:
	for seat: int in Seats.COUNT:
		if UnseenCards.mask_of(_hands[seat]) == 0:
			return seat
	return Seats.NONE


func _decide() -> Pattern:
	var counts: PackedByteArray = _hands[_turn]
	var mask: int = UnseenCards.mask_of(counts)
	var table: BotTable = _seat_table(_turn)
	# Generates only the lean moves, as Bot.considered would leave them.
	var legal: Array[Pattern] = MoveGenerator.generate(
		counts, mask, _current, table.rules, table.standing, true
	)
	var budget: BotBudget = BotBudget.unlimited()
	var decomposer: HandDecomposer = _decomposers[_table_index(_turn)]
	return Bot.decide_play(_view(), legal, table, _config, budget, decomposer).pattern


func _seat_table(at: int) -> BotTable:
	var index: int = _table_index(at)
	if _tables[index] == null:
		var table: BotTable = _table.as_seat(at, _bombed)
		_tables[index] = table
		_decomposers[index] = HandDecomposer.new(
			table.rules, table.rank_map, _config.weights.memo_cap
		)
	return _tables[index]


func _table_index(at: int) -> int:
	return (Seats.COUNT if _bombed else 0) + at


func _view() -> SeatView:
	var sizes: PackedInt32Array = PackedInt32Array()
	for hand: PackedByteArray in _hands:
		var size: int = 0
		for rank: int in Ranks.COUNT:
			size += hand[rank]
		sizes.append(size)
	var history: Array[PublicPlay] = []
	if _current != null:
		history.append(PublicPlay.new(_owner, _current, _current.spent_counts()))
	var no_cards: Array[CardInstance] = []
	var public: PublicView = PublicView.new(
		_landlord, _turn, sizes, history, no_cards, _current, PackedInt32Array([0, 0, 0])
	)
	return SeatView.new(_turn, public, _hands[_turn].duplicate(), no_cards, _deck_counts)
