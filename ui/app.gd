class_name App
extends Control
## The game's root: owns the run controller, the hand model, the scene switcher and the
## screen host. Screens receive the app in open() and reach the run through its controller.
## New Run starts the full eight-Year run, or the one-Year demo when launched with --demo.
## On a first launch it asks for the family name, then offers the tutorial arrival.

## The demo's parameters, used for portraits and the Need cap.
const DEMO: DemoParams = preload("res://data/run/demo.tres")
## The command-line flag that makes New Run start the demo.
const DEMO_FLAG: String = "--demo"
## Setting key that is true once the content note has been seen.
const CONTENT_NOTE_SEEN: String = "content_note_seen"
## Path template for a demo seat's voice resource, filled with the villager name.
const DEMO_VOICE: String = "res://data/ui/voices/%s.tres"
## Scene path of each screen, by screen id.
const SCREENS: Dictionary[String, String] = {
	ScreenId.TITLE: "res://ui/screens/title_screen.tscn",
	ScreenId.SET_INTRO: "res://ui/screens/set_intro_screen.tscn",
	ScreenId.TABLE: "res://ui/table2d/table_screen.tscn",
	ScreenId.SET_SUMMARY: "res://ui/screens/set_summary_screen.tscn",
	ScreenId.STORE: "res://ui/screens/store_screen.tscn",
	ScreenId.YEAR_SUMMARY: "res://ui/screens/year_summary_screen.tscn",
	ScreenId.SETTINGS: "res://ui/screens/settings_screen.tscn",
	ScreenId.CONTROLS: "res://ui/screens/controls_screen.tscn",
	ScreenId.WINDOW: "res://ui/screens/window_screen.tscn",
	ScreenId.CREDITS: "res://ui/screens/credits_screen.tscn",
	ScreenId.DEMO_COMPLETE: "res://ui/screens/demo_complete_screen.tscn",
	ScreenId.DOSSIER: "res://ui/screens/dossier_screen.tscn",
	ScreenId.CONTENT_NOTE: "res://ui/screens/content_note_screen.tscn",
	ScreenId.RUN_SETUP: "res://ui/screens/run_setup_screen.tscn",
	ScreenId.ROUND_SUMMARY: "res://ui/screens/round_summary_screen.tscn",
	ScreenId.BLACK_MARKET: "res://ui/screens/black_market_screen.tscn",
	ScreenId.REEDUCATION: "res://ui/screens/reeducation_screen.tscn",
	ScreenId.ENDING: "res://ui/screens/ending_screen.tscn",
	ScreenId.COLLECTION: "res://ui/screens/collection_screen.tscn",
	ScreenId.VILLAGE_HISTORY: "res://ui/screens/village_history_screen.tscn",
	ScreenId.ARRIVAL: "res://ui/screens/arrival_screen.tscn",
	ScreenId.SURNAME: "res://ui/screens/surname_screen.tscn",
}

## Run screens, other than the table, where Escape opens the pause menu.
const MENU_SCREENS: Array[String] = [
	ScreenId.SET_INTRO,
	ScreenId.SET_SUMMARY,
	ScreenId.STORE,
	ScreenId.BLACK_MARKET,
	ScreenId.YEAR_SUMMARY
]

## True when New Run starts the demo. Tools set it before the app enters the tree.
var demo: bool = OS.get_cmdline_user_args().has(DEMO_FLAG)
## Seed for every run started from run setup, so a tool can replay a run; 0 uses the clock.
## Tools set it before the app enters the tree.
var fixed_seed: int = 0
## The run controller; screens change a run only through it.
var controller: RunController = null
## The player's hand, shared by both table views.
var hand: HandModel
## Shows one screen at a time and keeps a back stack.
var switcher: SceneSwitcher = null
## Full-screen post-processing pass drawn over every screen.
var post: PostProcess = null
## The tutorial arrival and the one-time tooltips. Screens ask it whether an action is allowed.
var arrival: Arrival
## Notice shown over every screen when the books are corrected.
var notice: BooksNotice = null
## Folder the previous session's files were copied to after an unclean exit; empty otherwise.
## Cleared once the title has told the player.
var kept_crash: String = ""
## True when the last run ended but its record could not be written to the profile, so its
## save was kept. Cleared once the title has told the player.
var kept_run: bool = false
## Run save read the player must be told about (restored from backup, damaged or from a
## newer version); null otherwise. Cleared once the title has told the player.
var run_read: SaveLoad = null
## Profile read the player must be told about (restored from backup, damaged or from a
## newer version); null otherwise. Cleared once the title has told the player.
var profile_read: SaveLoad = null
## The pause menu, shown over every screen except the table.
var menu: PauseMenu = null
var _wipe: ColorRect = null
var _wipe_layer: CanvasLayer = null

@onready var _host: Control = $Screens


func _ready() -> void:
	_apply_text_size()
	# The window mode is applied before anything shows, including the gate's notice.
	add_child(DisplayWindow.for_app(self))
	# A real launch first checks for another running copy or an unclean exit; a tool or test
	# that builds the app opens it at once.
	if not LaunchGate.guards(self):
		_open()
		return
	var gate: LaunchGate = LaunchGate.new()
	gate.opened.connect(_open)
	add_child(gate)


## Opens the app. `crash_folder` is where the previous session's files were copied after an
## unclean exit, or empty.
func _open(crash_folder: String = "") -> void:
	kept_crash = crash_folder
	# Read before anything can write a save, so the title reports what was on disk.
	var run_save: SaveLoad = Saves.run_service().load_save()
	run_read = null if run_save.notice_key.is_empty() else run_save
	var profile: SaveLoad = Saves.profile_service().load_save()
	profile_read = null if profile.notice_key.is_empty() else profile
	arrival = Arrival.new(self, not ProfileSeen.exists(Saves.profile_service()))
	# Created here so an app that never opens (Quit on the "already open" notice) leaves
	# nothing outside the tree.
	controller = RunController.new()
	switcher = SceneSwitcher.new()
	post = PostProcess.new()
	notice = BooksNotice.new()
	_wipe = ColorRect.new()
	_wipe_layer = CanvasLayer.new()
	menu = PauseMenu.new()
	add_child(controller)
	add_child(switcher)
	add_child(post)
	Settings.changed.connect(_on_setting)
	_wipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wipe.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wipe.modulate.a = 0.0
	_wipe_layer.layer = PostProcess.LAYER - 1
	_wipe_layer.add_child(_wipe)
	add_child(_wipe_layer)
	add_child(arrival.layer)
	add_child(ThemedLayer.of(menu, PauseMenu.LAYER))
	menu.wire(self)
	add_child(ThemedLayer.of(notice, BooksNotice.LAYER))
	# Positions every tooltip beside its target, clear of the target and its button.
	add_child(TipPlacer.new())
	notice.watch(controller)
	hand = HandModel.new(controller)
	var scenes: Dictionary[String, PackedScene] = {}
	for screen_id: String in SCREENS:
		scenes[screen_id] = load(SCREENS[screen_id])
	switcher.setup(_host, scenes)
	show_screen(_opening_screen(), true)


## Releases the art cached for the session.
func _exit_tree() -> void:
	ArtStages.release()


## Opens the pause menu on Escape on run screens other than the table, which handles its own.
func _unhandled_input(event: InputEvent) -> void:
	if menu == null or not event.is_action_pressed("ui_cancel") or menu.visible:
		return
	if MENU_SCREENS.has(switcher.current_id()):
		menu.open()
		get_viewport().set_input_as_handled()


## True while the pause menu is showing.
func menu_is_open() -> bool:
	return menu != null and menu.visible


## The first screen of this launch: the content note until seen, then the arrival's next screen.
func _opening_screen() -> String:
	if not bool(Settings.value(CONTENT_NOTE_SEEN)):
		return ScreenId.CONTENT_NOTE
	return arrival.next_screen()


## Shows a screen and passes it the app. `replace` drops the back stack entry. The screen
## appears through a fade from `veil`.
func show_screen(screen_id: String, replace: bool = false, veil: Color = ScreenKit.INK) -> Node:
	_play_wipe(veil)
	return _opened(switcher.replace(screen_id) if replace else switcher.push(screen_id))


## Replaces the current screen with `screen_id` with no wipe and no sound, for pages that
## happen in one place, as the first-launch pages do at the register.
func show_in_place(screen_id: String) -> Node:
	return _opened(switcher.replace(screen_id))


## Rebuilds the current screen, keeping the back stack, and passes it the app.
func reopen() -> void:
	_opened(switcher.reload())


## Fades the screen-wide wipe from `veil` to transparent. Skipped under reduced motion.
func _play_wipe(veil: Color) -> void:
	if UiMotion.reduced():
		return
	Audio.fill(AudioEvents.MOTION_WIPE)
	_wipe.color = veil
	_wipe.modulate.a = 1.0
	var tween: Tween = _wipe.create_tween()
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_wipe, "modulate:a", 0.0, UiMotion.PRESETS.wipe_time)


## Rebuilds the theme when the text size changes. Pieces that set their own sizes pick it up
## when their screen is rebuilt.
func _on_setting(key: String) -> void:
	if key == TextSize.SETTING:
		_apply_text_size()


## Applies the text size to the app theme and the project fallback theme.
func _apply_text_size() -> void:
	theme = CommonsTheme.build()
	var fallback: Theme = ThemeDB.get_project_theme()
	if fallback != null:
		fallback.default_font_size = TextSize.px(CommonsTheme.STYLE.body_size)


## Goes back one screen. Returns false at the bottom of the stack.
func back() -> bool:
	if not switcher.back():
		return false
	_opened(switcher.current())
	return true


## Passes the screen the app and tells the arrival which screen is showing.
func _opened(screen: Node) -> Node:
	if screen.has_method("open"):
		screen.call("open", self)
	arrival.shown(switcher.current_id())
	return screen


## Starts the demo, or the eight-Year run with `full`, with the given household and stake.
## Returns false, starting nothing, when the profile has not unlocked them.
func new_run(seed_value: int, full: bool = false, household: String = "", stake: int = 0) -> bool:
	var request: RunRequest = RunRequest.new(
		RunRequest.FULL if full else RunRequest.DEMO, seed_value
	)
	if full:
		request.household = household
		request.stake = stake
	KeptSeat.forget()
	DealMoments.forget()
	if not controller.start(request, Saves.run_service(), Saves.profile_service()):
		return false
	GameLog.run_started("full" if full else "demo", seed_value)
	return true


## Continues the saved run as the kind it was saved as. Returns false if it cannot load.
func continue_run() -> bool:
	if not controller.continue_saved(Saves.run_service(), Saves.profile_service()):
		return false
	DealMoments.resumed(controller.set_events())
	GameLog.run_resumed(controller.run.run_seed())
	return true


## Leaves the run for the title, whether abandoned from the menu or finished. An abandoned
## run's save is cleared. A finished run's save is cleared once the profile holds its
## record; if the profile cannot be written the save is kept so Continue reopens the ending.
func leave_run() -> void:
	KeptSeat.forget()
	DealMoments.forget()
	# The arrival is never saved: leaving it must not touch a real run's save.
	if not arrival.is_running():
		var keep: bool = false
		if controller.has_run():
			var is_over: bool = controller.awaiting() == RunController.AWAIT_RUN_OVER
			GameLog.run_ended(controller.run.run_seed(), "finished" if is_over else "abandoned")
			keep = is_over and not controller.is_profile_whole()
		# Drop the run before clearing its save, so a villager still thinking cannot submit a
		# play afterwards and write the save back.
		controller.drop()
		kept_run = keep
		if not keep:
			Saves.run_service().delete()
	show_screen(ScreenId.TITLE, true)


## Continues the saved run on the screen it stopped at. If the save fails to load, goes to
## the title, which explains why.
func resume_to_screen() -> void:
	if not continue_run():
		var loaded: SaveLoad = Saves.run_service().load_save()
		run_read = null if loaded.notice_key.is_empty() else loaded
		show_screen(ScreenId.TITLE, true)
		return
	show_screen(screen_for(controller.awaiting()), true)


## The screen for the state the run is waiting on.
func screen_for(awaiting: int) -> String:
	match awaiting:
		RunController.AWAIT_SET_OVER:
			return ScreenId.SET_SUMMARY
		RunController.AWAIT_STORE:
			return ScreenId.STORE
		RunController.AWAIT_REEDUCATION:
			return ScreenId.REEDUCATION
		RunController.AWAIT_RUN_OVER:
			# A full run ends on the ending screen; the demo ends on the Year summary.
			return ScreenId.ENDING if controller.seats.has_village() else ScreenId.YEAR_SUMMARY
	return ScreenId.TABLE


## True when a run save, or its backup, holds a run Continue can pick up.
func has_saved_run() -> bool:
	return RunStarter.resumable(Saves.run_service())


## The seat's surname, used by the table and speech.
func seat_name(seat: int) -> String:
	var key: String = controller.seats.seated_name_key(seat) if _in_run() else ""
	return tr(key if not key.is_empty() else DEMO.name_keys[seat])


## The seated family's speech lines, or null for the demo's fixed seats.
func seat_speech(seat: int) -> SpeechBook:
	var family: FamilyDef = _seated_family(seat)
	return null if family == null else family.speech


## The seated family's voice, or the demo seat's voice looked up by villager name.
func seat_voice(seat: int) -> VoiceProfile:
	if _seated_family(seat) != null:
		return controller.seats.seated_voice(seat)
	var path: String = DEMO_VOICE % seat_voice_bank(seat)
	return load(path) if ResourceLoader.exists(path) else null


## Name of the seat's letter bank under audio/voices: the family id.
func seat_voice_bank(seat: int) -> String:
	var family: FamilyDef = _seated_family(seat)
	if family != null:
		return family.id
	if seat >= DEMO.name_keys.size():
		return ""
	return DEMO.name_keys[seat].trim_prefix("villager.")


## The seat's portrait cropped around the face to the aspect ratio of `box`; uncropped if
## `box` is zero.
func seat_portrait(seat: int, box: Vector2 = Vector2.ZERO) -> Texture2D:
	var family: FamilyDef = _seated_family(seat)
	if family != null:
		if family.portrait == null:
			return null
		var face: Texture2D = ArtStages.resolve(family.portrait)
		if box == Vector2.ZERO:
			return face
		return FaceCrop.crop(face, family.portrait_face, box.x / box.y)
	if seat >= DEMO.portraits.size() or DEMO.portraits[seat] == null:
		return null
	var picture: Texture2D = ArtStages.resolve(DEMO.portraits[seat])
	if box == Vector2.ZERO or seat >= DEMO.portrait_faces.size():
		return picture
	return FaceCrop.crop(picture, DEMO.portrait_faces[seat], box.x / box.y)


## The most Need the demo lets the player declare.
func need_cap() -> int:
	return DEMO.need_cap


## How many Sets make a Year.
func sets_per_year() -> int:
	return SetConfig.SETS_PER_YEAR


## The most rounds a Set can take in the current run.
func max_rounds() -> int:
	return controller.figures.max_rounds() if _in_run() else DEMO.sets.max_rounds


## Seconds between table events. Shorter under reduced motion, longer during the arrival.
func motion_step() -> float:
	var presets: MotionPresets = UiMotion.PRESETS
	var pace: int = clampi(
		int(Settings.value(SettingsPanel.PACE_SETTING)), 0, presets.pace_scales.size() - 1
	)
	var step: float = UiMotion.seconds(presets.event_step) * presets.pace_scales[pace]
	return step * (presets.arrival_scale if arrival.is_running() else 1.0)


func _in_run() -> bool:
	return controller != null and controller.has_run()


## The family in the seat, or null before any run and for the demo's fixed seats.
func _seated_family(seat: int) -> FamilyDef:
	return controller.seats.seated_family(seat) if _in_run() else null
