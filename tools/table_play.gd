class_name TablePlay
extends RefCounted
## Opens the app's table in the running window and has a bot play a Set at real pacing,
## recording each frame's time and the scene's node count during rounds. Needs a real window.
## The app and controller are reached by name because a --script tool compiles before autoloads.

const WARMUP_FRAMES: int = 30
const USEC_PER_MSEC: float = 1000.0

## Frame durations in milliseconds, and the node count at each frame inside a round.
var frame_ms: PackedFloat64Array = []
var node_counts: PackedInt64Array = []
## The app and its table screen, set by `open()`.
var app: Node = null
var table: Node = null


## Loads the app, calls `start` with it to begin a run, then shows the table. The run saves
## in the tool's own sandbox folder (see WalkProfile), chosen by `options`.
func open(tree: SceneTree, start: Callable, options: ToolOptions) -> Node:
	WalkProfile.keep_run(tree.root, "table_play", options)
	var scene: PackedScene = load("res://ui/main.tscn")
	app = scene.instantiate()
	tree.root.add_child(app)
	start.call(app)
	table = app.call("show_screen", ScreenId.TABLE, true)
	return table


## Waits a few frames so the table settles before timing starts.
func warm_up(tree: SceneTree) -> void:
	for _frame: int in WARMUP_FRAMES:
		await tree.process_frame


## Plays by bot for `seconds`, or until the table is gone. Calls `on_frame` after each frame
## is timed, if valid. With `act` false the bot does not play.
func play_set(tree: SceneTree, seconds: float, on_frame: Callable, act: bool) -> void:
	var controller: Node = app.get("controller")
	var script: GDScript = load("res://tests/support/controller_script.gd")
	var driver: Object = script.new()
	var started: int = Time.get_ticks_msec()
	var previous_usec: int = Time.get_ticks_usec()
	while Time.get_ticks_msec() - started < int(seconds * 1000.0):
		await tree.process_frame
		var current_usec: int = Time.get_ticks_usec()
		frame_ms.append((current_usec - previous_usec) / USEC_PER_MSEC)
		previous_usec = current_usec
		if on_frame.is_valid():
			on_frame.call()
		var in_round: bool = WalkBase.view(controller, "table").call("seat_view") != null
		if in_round:
			node_counts.append(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
		if not is_instance_valid(table) or table.get_parent() == null:
			break
		var events: Node = WalkBase.member(table, "player")
		if events.call("is_idle") and act:
			driver.call("act", controller)
		elif act:
			_let_result_go(tree)


## Dismisses the round result once it can be dismissed, by clicking the window centre like a
## player, so the bot can play on.
func _let_result_go(tree: SceneTree) -> void:
	var result: Object = WalkBase.member(WalkBase.member(table, "moments"), "result")
	if result == null or not bool(result.call("can_let_go")):
		return
	var center: Vector2 = tree.root.get_visible_rect().get_center()
	for pressed: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.device = InputEvent.DEVICE_ID_MOUSE
		click.pressed = pressed
		click.position = center
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		tree.root.push_input(click, true)
