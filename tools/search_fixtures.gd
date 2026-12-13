extends SceneTree
## Plays seeded deals with Expert against Hard under every variant in SearchPositions and
## writes, for each searched decision, the input of every rollout, what its unseen cards are
## dealt from and the GDScript rollout's winner and moves in order: one file per variant,
## plus the engine's random floats for the seeds the rollout policy rolls with.
## The "habits" variant plays the plain deals with rollouts in which each seat adds its own
## bonus per hand type to the plays it scores (SEAT_HABITS). native/search's tests replay
## them. Checks each unbiased decision's first sample against ExpertSearch.roll and exits 1
## on a mismatch.

const USAGE: String = "search_fixtures.gd -- [--deals N] [--seed N] [--variants a,b] [--out DIR]"
const DEFAULT_OUT: String = "native/search/tests/fixtures"
const RANDOM_FILE: String = "random.txt"
## The bit the rollout policy's roll seed sets for a play on the table.
const HISTORY_BIT: int = 1 << 8
## Seeds checked besides those the decisions' hands give: the edges of a 64-bit seed.
const EDGE_SEEDS: Array[int] = [0, 1, -1, 1 << 62]
## The variant whose rollouts give each seat a bonus per hand type.
const HABITS: String = "habits"
## The variant whose deals and table the habits variant plays.
const HABITS_TABLE: String = "plain"
## Each seat's bonuses in the habits variant, one row per deal in turn: per seat, pairs of a
## Pattern.Type and the bonus added to its plays. Sizes include values a 32-bit float rounds
## and a negative one.
const SEAT_HABITS: Array[Array] = [
	[
		[[Pattern.Type.PAIR, 0.8]],
		[
			[Pattern.Type.STRAIGHT, 1.5],
			[Pattern.Type.PAIR_CHAIN, 1.5],
			[Pattern.Type.AIRPLANE, 1.5]
		],
		[],
	],
	[
		[],
		[[Pattern.Type.TRIO, 2.0], [Pattern.Type.TRIO_SINGLE, 2.0], [Pattern.Type.TRIO_PAIR, 2.0]],
		[[Pattern.Type.BOMB, 0.6], [Pattern.Type.ROCKET, 0.6], [Pattern.Type.PAIR, 0.3]],
	],
	[
		[[Pattern.Type.SINGLE, -0.7]],
		[[Pattern.Type.PAIR, 3.1]],
		[[Pattern.Type.STRAIGHT, 0.45], [Pattern.Type.TRIO_PAIR, 1.1]],
	],
]

var _positions: SearchPositions = SearchPositions.new()
var _file: FileAccess
var _decisions: int = 0
var _rollouts: int = 0
var _moves: int = 0
var _mismatches: int = 0
var _seeds: Dictionary[int, bool] = {}
var _write_failed: bool = false
# Each seat's bonus per Pattern.Type for the deal being recorded; empty for none.
var _seat_biases: Array[PackedFloat32Array] = []


func _initialize() -> void:
	var options: ToolOptions = ToolOptions.new(USAGE)
	var deals: int = options.integer("deals", 1, 1)
	var first_seed: int = options.integer("seed", 0, 0)
	var known: PackedStringArray = SearchPositions.VARIANTS.duplicate()
	known.append(HABITS)
	var variants: PackedStringArray = options.text("variants", ",".join(known)).split(",")
	var out: String = options.path("out", DEFAULT_OUT)
	for variant: String in variants:
		if not known.has(variant):
			options.refuse("Unknown variant '%s'." % variant)
	if options.failed():
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	for variant: String in variants:
		if not _write_variant(out, variant, first_seed, deals):
			quit(1)
			return
	if not _write_random(out.path_join(RANDOM_FILE)):
		quit(1)
		return
	if _write_failed:
		printerr("Can't write the fixtures under %s" % out)
		quit(1)
		return
	var faults: int = _mismatches + _positions.illegal
	print(
		(
			"%d mismatches against ExpertSearch.roll, %d illegal actions"
			% [_mismatches, _positions.illegal]
		)
	)
	quit(1 if faults > 0 else 0)


func _write_variant(out: String, variant: String, first_seed: int, deals: int) -> bool:
	var path: String = out.path_join(variant + ".txt")
	_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null:
		printerr("Can't write %s: %s" % [path, error_string(FileAccess.get_open_error())])
		return false
	var before: Vector3i = Vector3i(_decisions, _rollouts, _moves)
	_store("# Rollout fixtures for native/search, written by tools/search_fixtures.gd.")
	var played: String = HABITS_TABLE if variant == HABITS else variant
	var count: int = (
		maxi(deals, SEAT_HABITS.size())
		if variant == HABITS
		else SearchPositions.deal_count(variant, deals)
	)
	for deal_seed: int in range(first_seed, first_seed + count):
		_seat_biases.clear()
		if variant == HABITS:
			_seat_biases = habit_rows(deal_seed)
		_positions.play_deal(played, deal_seed, _record.bind(deal_seed))
	_seat_biases.clear()
	_file.close()
	print(
		(
			"%s: %d decisions, %d rollouts, %d moves"
			% [variant, _decisions - before.x, _rollouts - before.y, _moves - before.z]
		)
	)
	return true


func _record(decision: SearchDecision, deal_seed: int) -> PackedByteArray:
	var position: BotPosition = decision.position
	_store(
		(
			"decision %d deal %d seat %d landlord %d"
			% [_decisions, deal_seed, position.seat, position.view.public.landlord]
		)
	)
	_decisions += 1
	_store("rules " + _ints(SearchEncoding.rules(position.table)))
	var weights: PackedFloat64Array = SearchEncoding.weights(position.config.weights)
	if not _seat_biases.is_empty():
		weights.append_array(SearchEncoding.type_biases(_seat_biases))
	_store("weights " + " ".join(_float_bits(weights)))
	var encoded: PackedInt64Array = SearchEncoding.position(position, decision.candidates)
	_store("position " + _ints(encoded))
	_store("deal " + _ints(SearchEncoding.deal(position)))
	_store("hands " + SearchEncoding.hands(decision.samples).hex_encode())
	var results: PackedByteArray = PackedByteArray()
	for sample: int in decision.samples.size():
		for hand: PackedByteArray in decision.samples[sample]:
			_seeds[CountKey.encode(hand) ^ HISTORY_BIT] = true
		for candidate: int in decision.candidates.size():
			var rollout: RecordedRollout = RecordedRollout.played(
				position, decision.hands(sample), decision.candidates[candidate], _seat_biases
			)
			var result: int = rollout.result(position)
			# ExpertSearch.roll plays every seat without a bias.
			if (
				sample == 0
				and _seat_biases.is_empty()
				and result != decision.roll(sample, candidate)
			):
				_mismatches += 1
				printerr(
					(
						"decision %d candidate %d differs from ExpertSearch.roll"
						% [_decisions - 1, candidate]
					)
				)
			results.append(result)
			_store_rollout(sample, candidate, result, rollout)
	return results


func _store_rollout(sample: int, candidate: int, result: int, rollout: RecordedRollout) -> void:
	var tokens: PackedStringArray = PackedStringArray(
		["roll", str(sample), str(candidate), str(result), str(rollout.winner)]
	)
	for move: Pattern in rollout.moves:
		tokens.append(move_token(move))
	_store(" ".join(tokens))
	_rollouts += 1
	_moves += rollout.moves.size()


## Returns each seat's bonus per Pattern.Type in the habits variant's deal `deal_seed`.
static func habit_rows(deal_seed: int) -> Array[PackedFloat32Array]:
	var rows: Array[PackedFloat32Array] = []
	for seat_habits: Array in SEAT_HABITS[deal_seed % SEAT_HABITS.size()]:
		var row: PackedFloat32Array = PackedFloat32Array()
		row.resize(Pattern.Type.size())
		for habit: Array in seat_habits:
			row[int(habit[0])] = float(habit[1])
		rows.append(row)
	return rows


## Returns a play as one short token: "p" for a pass, else the key in hex and the main rank,
## then "k" and the kickers' count key, "s" and the spent count key, and "w" when the main
## rank is wild, each only when it applies.
static func move_token(move: Pattern) -> String:
	if move.type == Pattern.Type.PASS:
		return "p"
	var encoded: PackedInt64Array = SearchEncoding.pattern(move)
	var token: String = "%x.%d" % [move.key, move.main_rank]
	if encoded[6] != 0:
		token += "k%x" % encoded[6]
	if encoded[7] != SearchEncoding.NO_SPENT:
		token += "s%x" % encoded[7]
	if move.main_wild:
		token += "w"
	return token


func _store(line: String) -> void:
	if not _file.store_line(line):
		_write_failed = true


func _write_random(path: String) -> bool:
	var lines: PackedStringArray = PackedStringArray(
		["# RandomStream.next_float for each seed, as the float's bytes in hex."]
	)
	var seeds: Array[int] = EDGE_SEEDS.duplicate()
	seeds.append_array(_seeds.keys())
	for seed_value: int in seeds:
		var value: float = RandomStream.new(seed_value).next_float()
		lines.append("float %d %s" % [seed_value, _float_bits(PackedFloat64Array([value]))[0]])
	return ToolFiles.write(path, "\n".join(lines) + "\n") == OK


static func _ints(values: PackedInt64Array) -> String:
	var words: PackedStringArray = PackedStringArray()
	for value: int in values:
		words.append(str(value))
	return " ".join(words)


static func _float_bits(values: PackedFloat64Array) -> PackedStringArray:
	var words: PackedStringArray = PackedStringArray()
	for value: float in values:
		words.append(PackedFloat64Array([value]).to_byte_array().hex_encode())
	return words
