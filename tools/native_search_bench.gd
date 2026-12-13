extends SceneTree
## Times the Expert search's rollouts in GDScript (ExpertSearch.roll) and through the native
## extension (NativeSearch.roll_many, one call per decision) on the same decisions, from the
## deals SearchPositions plays, and checks both give the same results. Loads the extension
## from its file under native/, so the game never loads it. Exits 1 on a difference or when
## the extension does not load.

const USAGE: String = (
	"native_search_bench.gd -- [--deals N] [--seed N] [--variants a,b]" + " [--extension PATH]"
)
const DEFAULT_EXTENSION: String = "native/search_gd/search_gd.gdextension"
const NATIVE_CLASS: String = "NativeSearch"
const NATIVE_METHOD: String = "roll_many"
## Samples by candidates in a full Expert decision.
const FULL_DECISION: float = 48.0 * 3.0
const USEC_PER_MSEC: float = 1000.0

var _positions: SearchPositions = SearchPositions.new()
var _native: Object
var _differences: int = 0
var _rollouts: int = 0
## Microseconds per decision: GDScript rollouts, encoding the input, the native call.
var _script_usec: PackedInt64Array = PackedInt64Array()
var _encode_usec: PackedInt64Array = PackedInt64Array()
var _native_usec: PackedInt64Array = PackedInt64Array()


func _initialize() -> void:
	var options: ToolOptions = ToolOptions.new(USAGE)
	var deals: int = options.integer("deals", 1, 1)
	var first_seed: int = options.integer("seed", 0, 0)
	var all_variants: String = ",".join(SearchPositions.VARIANTS)
	var variants: PackedStringArray = options.text("variants", all_variants).split(",")
	var extension: String = options.path("extension", DEFAULT_EXTENSION)
	for variant: String in variants:
		if not SearchPositions.VARIANTS.has(variant):
			options.refuse("Unknown variant '%s'." % variant)
	if options.failed():
		quit(2)
		return
	var status: GDExtensionManager.LoadStatus = GDExtensionManager.load_extension(extension)
	if status != GDExtensionManager.LOAD_STATUS_OK or not ClassDB.class_exists(NATIVE_CLASS):
		printerr("Can't load %s (status %d)" % [extension, status])
		quit(1)
		return
	_native = ClassDB.instantiate(NATIVE_CLASS)
	for variant: String in variants:
		for deal_seed: int in range(
			first_seed, first_seed + SearchPositions.deal_count(variant, deals)
		):
			_positions.play_deal(variant, deal_seed, _compare)
	_report()
	quit(1 if _differences > 0 or _positions.illegal > 0 else 0)


func _compare(decision: SearchDecision) -> PackedByteArray:
	var started: int = Time.get_ticks_usec()
	var results: PackedByteArray = PackedByteArray()
	for sample: int in decision.samples.size():
		for candidate: int in decision.candidates.size():
			results.append(decision.roll(sample, candidate))
	var encoding_started: int = Time.get_ticks_usec()
	var position: BotPosition = decision.position
	var rules: PackedInt64Array = SearchEncoding.rules(position.table)
	var weights: PackedFloat64Array = SearchEncoding.weights(position.config.weights)
	var encoded: PackedInt64Array = SearchEncoding.position(position, decision.candidates)
	var hands: PackedByteArray = SearchEncoding.hands(decision.samples)
	var call_started: int = Time.get_ticks_usec()
	var native: PackedByteArray = _native.call(NATIVE_METHOD, rules, weights, encoded, hands)
	var finished: int = Time.get_ticks_usec()
	_script_usec.append(encoding_started - started)
	_encode_usec.append(call_started - encoding_started)
	_native_usec.append(finished - call_started)
	_rollouts += results.size()
	if native != results:
		_differences += 1
		printerr("decision %d: native results differ" % (_script_usec.size() - 1))
	return results


func _report() -> void:
	var decisions: int = _script_usec.size()
	print("%d decisions, %d rollouts, %d differences" % [decisions, _rollouts, _differences])
	if decisions == 0:
		return
	print("path             per rollout  per decision (median)  per 48x3")
	_line("GDScript", _script_usec)
	_line("native call", _native_usec)
	_line("encode + call", _sum(_encode_usec, _native_usec))
	var script_total: float = _total(_script_usec)
	print("speed-up, call only %.1fx" % (script_total / _total(_native_usec)))
	print(
		(
			"speed-up, encode and call %.1fx"
			% (script_total / (_total(_native_usec) + _total(_encode_usec)))
		)
	)


func _line(label: String, usec: PackedInt64Array) -> void:
	var total: float = _total(usec)
	var per_rollout: float = total / _rollouts
	var ordered: PackedInt64Array = usec.duplicate()
	ordered.sort()
	@warning_ignore("integer_division")
	var median: int = ordered[ordered.size() / 2]
	print(
		(
			"%-15s %9.1f us  %9.2f ms (%.2f ms)  %8.2f ms"
			% [
				label,
				per_rollout,
				total / usec.size() / USEC_PER_MSEC,
				median / USEC_PER_MSEC,
				per_rollout * FULL_DECISION / USEC_PER_MSEC,
			]
		)
	)


static func _total(usec: PackedInt64Array) -> float:
	var total: int = 0
	for value: int in usec:
		total += value
	return float(total)


static func _sum(first: PackedInt64Array, second: PackedInt64Array) -> PackedInt64Array:
	var result: PackedInt64Array = first.duplicate()
	for index: int in result.size():
		result[index] += second[index]
	return result
