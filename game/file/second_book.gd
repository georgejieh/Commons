class_name SecondBook
extends RefCounted
## A masked copy of the run's key figures, taken after each command and compared before the
## next. Each figure is XORed with its own random key, so a memory scan never finds it.
## The book holds one loop; for another loop, or one that advanced without the controller,
## there is nothing to compare and the book is only resealed.

## Names of the run figures the book masks and compares, as in RunCorrections.
const FIGURES: Array[String] = RunCorrections.FIGURES

var _keys: PackedInt64Array = PackedInt64Array()
var _masked: PackedInt64Array = PackedInt64Array()
var _sealed: bool = false
var _loop_id: int = 0
var _run_id: String = ""
var _commands: int = 0
var _checkpoint: Dictionary = {}


func _init() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.randomize()
	for _figure_key: String in FIGURES:
		_keys.append((random.randi() << 32) ^ random.randi())
	_masked.resize(FIGURES.size())


## Stores a masked copy of the loop's current figures.
func seal(loop: RunLoop) -> void:
	var values: PackedInt64Array = _values(loop.state)
	for index: int in FIGURES.size():
		_masked[index] = values[index] ^ _keys[index]
	_sealed = true
	_loop_id = loop.get_instance_id()
	_run_id = loop.state.identity.id
	_commands = loop.record.commands.size()
	_checkpoint = loop.record.checkpoint


## Forgets the loop.
func clear() -> void:
	_sealed = false
	_checkpoint = {}


## True when the book holds `loop` as last sealed: same loop and run, no new command or
## checkpoint.
func holds(loop: RunLoop) -> bool:
	return (
		_sealed
		and _loop_id == loop.get_instance_id()
		and _run_id == loop.state.identity.id
		and _commands == loop.record.commands.size()
		and is_same(_checkpoint, loop.record.checkpoint)
	)


## Returns each figure of `state` that differs from the book, by name, with its current
## value: whole figures as ints, progress as a float.
func differences(state: RunState) -> Dictionary:
	var found: Dictionary = {}
	var values: PackedInt64Array = _values(state)
	for index: int in FIGURES.size():
		if (values[index] ^ _keys[index]) == _masked[index]:
			continue
		var figure: String = FIGURES[index]
		found[figure] = _figure(state, figure)
	return found


## Writes the book's figures back into `state`.
func restore(state: RunState) -> void:
	for index: int in FIGURES.size():
		var value: int = _masked[index] ^ _keys[index]
		match FIGURES[index]:
			RunCorrections.COUPONS:
				state.coupons = value
			RunCorrections.PROGRESS:
				state.set_progress = _float_of(value)
			RunCorrections.FAMINE:
				state.famine = value
			RunCorrections.DENUNCIATION:
				state.denunciation = value
			RunCorrections.RESENTMENT:
				state.resentment = value
			RunCorrections.NORM:
				state.norm_steps = value


func _values(state: RunState) -> PackedInt64Array:
	var values: PackedInt64Array = PackedInt64Array()
	for figure: String in FIGURES:
		if figure == RunCorrections.PROGRESS:
			values.append(_bits_of(state.set_progress))
		else:
			values.append(int(_figure(state, figure)))
	return values


static func _figure(state: RunState, figure: String) -> Variant:
	match figure:
		RunCorrections.COUPONS:
			return state.coupons
		RunCorrections.PROGRESS:
			return state.set_progress
		RunCorrections.FAMINE:
			return state.famine
		RunCorrections.DENUNCIATION:
			return state.denunciation
		RunCorrections.RESENTMENT:
			return state.resentment
	return state.norm_steps


# A float's bits as an integer, so it can be masked like the other figures.
static func _bits_of(value: float) -> int:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(8)
	bytes.encode_double(0, value)
	return bytes.decode_s64(0)


static func _float_of(bits: int) -> float:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(8)
	bytes.encode_s64(0, bits)
	return bytes.decode_double(0)
