extends SceneTree
## Plays the game through its real UI with mouse events and photographs it. Needs --demo or
## --tutorial:
##   godot --path . --script res://tools/playtest.gd -- --demo --rounds 6 --out reports/playtest
##   godot --path . --script res://tools/playtest.gd -- --tutorial --out reports/tutorial
## Takes --grayscale, --reduced-motion, --text-size N (see DisplayFlags), --profile NAME for its
## own save folder and, for the demo, --seed N to replay a run. Needs a window for pictures;
## with --headless it names each frame. Prints MISS and MISCLICK lines; exits 1 on any, 2 on
## bad options.

const USAGE: String = (
	"playtest.gd -- (--demo [--rounds N] [--seed N] | --tutorial) [--out DIR] [--profile NAME]"
	+ " [--grayscale] [--reduced-motion] [--text-size N]"
)
const DEFAULT_OUT: String = "reports/playtest"
const DEFAULT_ROUNDS: int = 6
## Sandbox folder names for the two walks' saves (see WalkProfile).
const DEMO_BASE: String = "playtest"
const TUTORIAL_BASE: String = "playtest_tutorial"
## Frames per second a headless run is paced at.
const HEADLESS_FPS: int = 60

var _options: ToolOptions
var _rounds: int
var _seed: int


func _initialize() -> void:
	_options = ToolOptions.new(USAGE)
	if _options.has("demo") == _options.has("tutorial"):
		_options.refuse("Needs --demo or --tutorial, and not both.")
	_rounds = _options.integer("rounds", DEFAULT_ROUNDS, 1)
	if _options.has("seed") and _options.has("tutorial"):
		_options.refuse("--seed plays the demo again; the arrival deals its own decks.")
	_seed = _options.integer("seed", int(Time.get_unix_time_from_system()), 1)
	DisplayFlags.text_size(_options)
	var out_dir: String = _options.path("out", DEFAULT_OUT)
	if _options.failed():
		quit(2)
		return
	if _options.has("demo"):
		print("seed %d" % _seed)
	if DisplayServer.get_name() == "headless":
		# Pace like a window so the step time limit matches the waits it guards.
		Engine.max_fps = HEADLESS_FPS
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	WalkBase.begin(self, out_dir, _options)
	_run.call_deferred()


func _run() -> void:
	print(DisplayFlags.apply(root, _options))
	# Loaded at run time because the walks reference autoloads, which a --script tool can't see.
	if _options.has("tutorial"):
		var script: GDScript = load("res://tools/tutorial_walk.gd")
		var walk: Object = script.new()
		await walk.call("run", WalkProfile.folder(TUTORIAL_BASE, _options))
		var counts: Array = [WalkBase.shots, walk.get("clicks"), WalkBase.misses]
		print("tutorial shots=%d clicks=%d misclicks=%d" % counts)
	else:
		var script: GDScript = load("res://tools/playtest_demo.gd")
		var demo: Object = script.new()
		await demo.call("run", WalkProfile.folder(DEMO_BASE, _options), _rounds, _seed)
	print("layout findings=%d" % WalkBase.layout_found)
	quit(1 if WalkBase.misses > 0 else 0)
