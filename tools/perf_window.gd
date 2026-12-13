class_name PerfWindow
extends RefCounted
## Builds the budget rows that need a real window and a GPU: startup to the title, frame
## time during a Set, nodes created during a round, and resident memory with the table open.
## It reaches the app by name at run time, because a --script tool compiles before the
## autoloads exist. The demo it plays has no save and no profile, so the player's are safe.

const APP_SCENE: String = "res://ui/main.tscn"
const WINDOWLESS: String = "headless"
const NO_WINDOW: String = "needs a window and a GPU: run without --headless, with --windowed-rows"

var _tree: SceneTree
var _seed: int
var _seconds: float
var _options: ToolOptions


func _init(tree: SceneTree, first_seed: int, seconds: float, options: ToolOptions) -> void:
	_tree = tree
	_seed = first_seed
	_seconds = seconds
	_options = options


## Returns every windowed row as not measured, each with `reason`.
static func unmeasured(reason: String) -> Array[PerfRow]:
	return [
		PerfRow.unmeasured("Startup to title", PerfLimits.startup_budget(), reason),
		PerfRow.unmeasured("Frame time during play", PerfLimits.frame_budget(), reason),
		PerfRow.unmeasured("Nodes made during a round", "none", reason),
		PerfRow.unmeasured("Resident memory, table open", PerfLimits.memory_budget(), reason),
	]


## Returns true if the tool runs with a window and a GPU to measure.
static func has_window() -> bool:
	return DisplayServer.get_name() != WINDOWLESS


## Measures every windowed row and returns them in report order.
func measure() -> Array[PerfRow]:
	var rows: Array[PerfRow] = []
	rows.append(await _startup())
	var play: TablePlay = TablePlay.new()
	play.open(_tree, _start_demo, _options)
	await play.warm_up(_tree)
	await play.play_set(_tree, _seconds, Callable(), true)
	rows.append(_frame_row(play))
	rows.append(_node_row(play))
	rows.append(_memory_row(play.frame_ms.size()))
	play.app.queue_free()
	await _tree.process_frame
	return rows


## Starts the table's run as a demo, with no save and no profile.
func _start_demo(app: Node) -> void:
	var controller: Node = app.get("controller")
	var request: RunRequest = RunRequest.new(RunRequest.DEMO, _seed)
	request.writes_profile = false
	controller.call("start", request, null, null)


## Measures the milliseconds from engine start (as `Time.get_ticks_msec` counts) to the first
## frame drawn after the title shows. The tool loads and adds the main scene itself.
func _startup() -> PerfRow:
	var scene: PackedScene = load(APP_SCENE)
	var app: Node = scene.instantiate()
	_tree.root.add_child(app)
	var switcher: Object = app.get("switcher")
	var opened_id: String = String(switcher.call("current_id"))
	if opened_id != ScreenId.TITLE:
		app.call("show_screen", ScreenId.TITLE, true)
	await RenderingServer.frame_post_draw
	var msec: int = Time.get_ticks_msec()
	var shown_id: String = String(switcher.call("current_id"))
	app.queue_free()
	await _tree.process_frame
	var note: String = (
		"engine start to the first frame drawn after the title is shown, through this tool's own"
		+ " load of the main scene; the time before the engine's clock starts, the engine's own"
		+ " main-scene load and a title screen still fading in are not in it"
	)
	if opened_id != ScreenId.TITLE:
		note += "; the app opened on %s, so the title was shown by the tool" % opened_id
	if shown_id != ScreenId.TITLE:
		return PerfRow.unmeasured(
			"Startup to title", PerfLimits.startup_budget(), "the title was not shown"
		)
	return PerfRow.judged(
		"Startup to title",
		PerfLimits.startup_budget(),
		"%d ms" % msec,
		msec < PerfLimits.STARTUP_MAX_MS,
		"1 start",
		note
	)


func _frame_row(play: TablePlay) -> PerfRow:
	var sorted_ms: PackedFloat64Array = ToolStats.sorted_of(play.frame_ms)
	if sorted_ms.is_empty():
		return PerfRow.unmeasured(
			"Frame time during play", PerfLimits.frame_budget(), "no frames drawn"
		)
	var p99: float = ToolStats.nearest_rank(sorted_ms, 99)
	var measured: String = (
		"p50 %.2f ms, p99 %.2f ms, worst %.2f ms"
		% [ToolStats.nearest_rank(sorted_ms, 50), p99, sorted_ms[-1]]
	)
	return PerfRow.judged(
		"Frame time during play",
		PerfLimits.frame_budget(),
		measured,
		p99 < PerfLimits.FRAME_MAX_MS + PerfLimits.FRAME_SLACK_MS,
		"%d frames over %.0f s of a bot-played Set" % [sorted_ms.size(), _seconds],
		(
			"judged on p99 with %.1f ms of frame-clock slack; at the table's real pacing"
			% PerfLimits.FRAME_SLACK_MS
		)
	)


func _node_row(play: TablePlay) -> PerfRow:
	var counts: PackedInt64Array = play.node_counts.duplicate()
	counts.sort()
	if counts.is_empty():
		return PerfRow.unmeasured("Nodes made during a round", "none", "no round was in play")
	return PerfRow.judged(
		"Nodes made during a round",
		"none",
		"node count min %d, max %d" % [counts[0], counts[-1]],
		counts[0] == counts[-1],
		"%d frames inside a round" % counts.size()
	)


## Returns the resident memory after a Set at the table, with the engine's own figures
## beside it.
func _memory_row(frames: int) -> PerfRow:
	var resident: int = PerfMemory.resident_bytes()
	var engine: String = (
		"static %s, texture %s, video %s"
		% [
			PerfMemory.megabytes(PerfMemory.static_bytes()),
			PerfMemory.megabytes(PerfMemory.texture_bytes()),
			PerfMemory.megabytes(PerfMemory.video_bytes()),
		]
	)
	if resident == PerfMemory.NOT_AVAILABLE:
		return PerfRow.new(
			"Resident memory, table open",
			PerfLimits.memory_budget(),
			"resident memory was not measured on this platform; engine reports %s" % engine,
			PerfRow.Verdict.NOT_MEASURED,
			"",
			"no call gives the process's resident set here"
		)
	return PerfRow.judged(
		"Resident memory, table open",
		PerfLimits.memory_budget(),
		"resident %s" % PerfMemory.megabytes(resident),
		resident < PerfLimits.MEMORY_MAX_BYTES,
		"once, after %d frames of play" % frames,
		"%s; resident is the process's working set from the operating system" % engine
	)
