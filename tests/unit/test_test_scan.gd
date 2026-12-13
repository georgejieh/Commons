extends GdUnitTestSuite
## Scans tests and tools for patterns that let a test pass on nothing or depend on machine
## speed. The layer check's fixtures are excluded because they break the rules on purpose.

const FIXTURES: String = "res://tests/fixtures/"
## Matches a private member reached by a string name (get, set, call, Callable, has_method,
## connect or an index). A rename breaks such a reference silently, leaving a null.
const NAMED_REACH: String = (
	r"(?:\b(?:get|set|call|callv|call_deferred|set_deferred|has_method|connect|is_connected"
	+ r'|disconnect)\(|\bCallable\([^,()]*,|\[)\s*&?"_'
)
## Fixture with one line for each form NAMED_REACH must match.
const REACHES: String = "res://tests/fixtures/named_reach/reaches.gd"
## Matches another object's member read or called by its private name.
const PRIVATE_ACCESS: String = r"([\w)\]]+)\._([A-Za-z]\w*)"
## Engine frame callbacks that a test may call directly to step time.
const STEPS: Array[String] = ["process", "physics_process"]
## Comment marker required on the line above a frame callback called directly.
const STEPPED: String = "# Stepped:"
## Matches a wait for a fixed wall-clock time.
const WALL_CLOCK: String = r"\b(?:create_timer|await_millis|OS\.delay_(?:msec|usec))\("
## Comment marker required on the line above a fixed-time wait.
const TIMED: String = "# Timed:"


## Tests and tools reach what they check by typed name, never a private member by string,
## since a rename would leave the string reading null. Tests also avoid another object's
## private members, except _process or _physics_process under a "# Stepped:" comment.
func test_no_test_or_tool_reaches_a_private_member() -> void:
	var offences: PackedStringArray = []
	for path: String in _scripts(["res://tests", "res://tools"]):
		var code: PackedStringArray = ScriptText.code_of(SourceScan.read(path)).split("\n")
		var text: PackedStringArray = SourceScan.read(path).split("\n")
		for index: int in code.size():
			var line: String = code[index]
			if SourceScan.pattern(NAMED_REACH).search(line) != null:
				offences.append(_offence(path, index, line))
			if not path.begins_with("res://tests"):
				continue
			for hit: RegExMatch in SourceScan.pattern(PRIVATE_ACCESS).search_all(line):
				if hit.get_string(1) in ["self", "super"]:
					continue
				if STEPS.has(hit.get_string(2)) and _above(text, index).begins_with(STEPPED):
					continue
				offences.append(_offence(path, index, line))
	assert_array(offences).override_failure_message("\n".join(offences)).is_empty()


## NAMED_REACH matches every line of the fixture function, each of which reaches a private
## member by name.
func test_the_scan_sees_each_way_of_naming_a_private_member() -> void:
	var code: String = ScriptText.code_of(SourceScan.read(REACHES))
	var body: PackedStringArray = code.get_slice("-> void:", 1).strip_edges().split("\n")
	var missed: PackedStringArray = []
	for line: String in body:
		if SourceScan.pattern(NAMED_REACH).search(line) == null:
			missed.append(line.strip_edges())
	assert_int(body.size()).is_equal(8)
	assert_array(missed).override_failure_message("\n".join(missed)).is_empty()


## Tests wait through TestWait, not for a fixed time, which is slow when the event comes
## early and flaky when it comes late. A fixed wait is allowed only when the time is the
## subject (such as something that must not happen within it), under a "# Timed:" comment.
func test_no_test_waits_a_fixed_time_unless_the_time_is_the_subject() -> void:
	var offences: PackedStringArray = []
	for path: String in _scripts(["res://tests"]):
		var code: PackedStringArray = ScriptText.code_of(SourceScan.read(path)).split("\n")
		var text: PackedStringArray = SourceScan.read(path).split("\n")
		for index: int in code.size():
			var line: String = code[index]
			var timed: bool = _above(text, index).begins_with(TIMED)
			if SourceScan.pattern(WALL_CLOCK).search(line) != null and not timed:
				offences.append(_offence(path, index, line))
	assert_array(offences).override_failure_message("\n".join(offences)).is_empty()


## Returns every script under `roots` except the layer check's fixtures.
func _scripts(roots: Array[String]) -> PackedStringArray:
	var kept: PackedStringArray = []
	for path: String in SourceScan.files(roots, ["gd"]):
		if not path.begins_with(FIXTURES):
			kept.append(path)
	return kept


## Returns the line above `index`, without its indentation.
func _above(text: PackedStringArray, index: int) -> String:
	return text[index - 1].strip_edges() if index > 0 else ""


func _offence(path: String, index: int, line: String) -> String:
	return "%s:%d %s" % [path, index + 1, line.strip_edges()]
