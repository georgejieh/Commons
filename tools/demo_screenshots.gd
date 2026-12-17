extends SceneTree
## Opens the demo, starts a seeded run and saves a screenshot of each screen. Needs a window:
##   godot --path . --script res://tools/demo_screenshots.gd -- --out reports/shots
## Add --text-size N (0 Standard, 1 Large, 2 Largest), --grayscale or --reduced-motion (see
## DisplayFlags); they apply to this run only. With --headless it prints frame names only.

const SEED: int = 4242
const SCREENS: Array[String] = [
	ScreenId.TITLE,
	ScreenId.SET_INTRO,
	ScreenId.TABLE,
	ScreenId.STORE,
	ScreenId.SET_SUMMARY,
	ScreenId.SETTINGS,
	ScreenId.CONTROLS,
	ScreenId.DEMO_COMPLETE,
	ScreenId.CONTENT_NOTE,
	ScreenId.SURNAME,
	ScreenId.ARRIVAL
]
## The family name sealed in the register on the Arrival page.
const FAMILY: String = "Huang"
const SETTLE_FRAMES: int = 110
const NOTICE: String = "res://ui/screens/session_notice.gd"
const GATE: String = "res://ui/launch_gate.gd"
const SESSION: String = "res://data/session/session_params.tres"
## Kept-session folder shown in the notice, in the form the game names one. Only displayed;
## nothing is created there.
const KEPT: String = "user://crashes/2026-11-24T21.07.45"
const USAGE: String = (
	"demo_screenshots.gd -- [--out DIR] [--text-size N] [--grayscale] [--reduced-motion]"
	+ " [--profile NAME]"
)
const DEFAULT_OUT: String = "reports/shots"

var _out: String
var _options: ToolOptions
## False once a picture could not be saved; this fails the run.
var _saved: bool = true


func _initialize() -> void:
	_options = ToolOptions.new(USAGE)
	_out = _options.path("out", DEFAULT_OUT)
	DisplayFlags.text_size(_options)
	if _options.failed():
		quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	print(DisplayFlags.apply(root, _options))
	# Use Standard unless a size was given, regardless of the sandbox's settings file.
	if DisplayFlags.text_size(_options) < 0:
		DisplayFlags.settings(root).set_value(DisplayFlags.TEXT_SIZE_KEY, 0)
	WalkProfile.keep_run(root, "demo_screenshots", _options)
	# Loaded at run time because the scene references autoloads, which a --script tool can't see.
	var scene: PackedScene = load("res://ui/main.tscn")
	var app: Node = scene.instantiate()
	root.add_child(app)
	await _settle()
	await _shot(ScreenId.TITLE)
	await _notices(app)
	app.call("new_run", SEED)
	var arrival: Object = app.get("arrival")
	arrival.set("surname", FAMILY)
	for screen_id: String in SCREENS.slice(1):
		if screen_id == ScreenId.STORE:
			_finish_set(app)
		app.call("show_screen", screen_id, true)
		await _settle()
		await _shot(screen_id)
	quit(0 if _saved else 1)


## Captures the "already open" notice over the title, then the title as shown after a
## session that did not close.
func _notices(app: Node) -> void:
	var notices: GDScript = load(NOTICE)
	var seconds: int = load(GATE).call("wait_seconds", load(SESSION))
	var none: Callable = func() -> void: pass
	var open: Control = notices.call("already_open", seconds, none, none)
	app.add_child(open)
	await _settle()
	await _shot("notice_already_open")
	open.free()
	app.set("kept_crash", KEPT)
	app.call("show_screen", ScreenId.TITLE, true)
	await _settle()
	await _shot("notice_kept")


## Plays the first Set with a bot so the store and summary have content.
func _finish_set(app: Node) -> void:
	var controller: Node = app.get("controller")
	var script: GDScript = load("res://tests/support/controller_script.gd")
	var driver: Object = script.new()
	while driver.call("act", controller):
		pass
	controller.call("finish_set")


func _settle() -> void:
	for _frame: int in SETTLE_FRAMES:
		await process_frame


func _shot(frame_name: String) -> void:
	print("FRAME %s" % frame_name)
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	_saved = ToolFiles.save_png(image, _out.path_join(frame_name + ".png")) == OK and _saved
