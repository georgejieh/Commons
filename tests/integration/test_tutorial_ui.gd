# gdlint: disable=max-file-lines
# One walk of the arrival checks every step's slip, its light and its held line: a second
# suite would have to play the whole arrival again to reach the store.
extends GdUnitTestSuite
## The arrival through the app (ADR 0026): offered only with no profile save,
## after the content note; finished with the keyboard alone, its slip beside every step's
## target and never over it or the hand, in type 20 px or more, at 1920x1080 and
## 1280x800; finishing writes the profile's first save once, with the arrival seen, then
## run setup; skipping writes the same and goes to the title; quitting part-way writes
## nothing; a replay ends at the title and leaves the profile and a real run save as they
## were; a refused action pulses the slip; a follow-up stays until the player takes "Got it",
## never on a timer. The slip keeps
## clear of the brigade notice, and the store's detail slip stays closed while the
## arrival runs.

const SETTINGS: Array[String] = ["content_note_seen", "reduced_motion"]
const LEAST_TYPE: int = 20
const DARK_INK: float = 0.35
## The longest any wait may take, in milliseconds.
const WAIT_MSEC: int = 20000

static var _save_path: String = TestFolder.of("test_tutorial_ui") + "run.json"

var _app: App = null
var _was_size: Vector2i
var _saved: Dictionary[String, Variant] = {}


func before_test() -> void:
	_was_size = get_tree().root.size
	for key: String in SETTINGS:
		_saved[key] = Settings.value(key)
	Settings.set_value("content_note_seen", true)
	Settings.set_value("reduced_motion", true)
	Saves.use_run_path(_save_path)
	Saves.run_service().delete()
	Saves.profile_service().delete()


func after_test() -> void:
	get_tree().root.size = _was_size
	for key: String in _saved:
		Settings.set_value(key, _saved[key])
	Saves.run_service().delete()
	Saves.profile_service().delete()


func _launch() -> App:
	if _app != null and is_instance_valid(_app):
		_app.free()
	_app = AppKit.make(self)
	await await_idle_frame()
	return _app


## Takes the surname page's default with one press of Enter, for the Arrival page.
func _past_surname() -> void:
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.SURNAME)
	await TestInput.tap_key(self, KEY_ENTER)
	await await_idle_frame()


func _profile_bytes() -> String:
	var path: String = Saves.profile_service().path()
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


func test_no_profile_offers_the_arrival_and_a_profile_the_title() -> void:
	await _launch()
	await _past_surname()
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.ARRIVAL)
	var page: ArrivalScreen = _app.switcher.current()
	assert_str(page.text()).starts_with("The cart leaves you at the brigade office.")
	assert_object(get_viewport().gui_get_focus_owner()).is_same(page.sit_in_button())
	ProfileSeen.mark(Saves.profile_service(), ProfileSeen.TUTORIAL)
	await _launch()
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.TITLE)


func test_the_content_note_leads_to_the_arrival_on_a_first_launch() -> void:
	Settings.set_value("content_note_seen", false)
	await _launch()
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.CONTENT_NOTE)
	for node: Node in _app.switcher.current().find_children("*", "Button", true, false):
		(node as Button).pressed.emit()
		break
	await await_idle_frame()
	await _past_surname()
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.ARRIVAL)
	assert_bool(ProfileSeen.exists(Saves.profile_service())).is_false()
	# The note's Continue saved the settings this test changed: put the saved file back.
	for key: String in _saved:
		Settings.set_value(key, _saved[key])
	Settings.save()


func test_skip_asks_once_then_writes_the_profile_and_goes_to_the_title() -> void:
	await _launch()
	await _past_surname()
	var page: ArrivalScreen = _app.switcher.current()
	page.skip_button().pressed.emit()
	assert_bool(page.confirm().is_asking()).is_true()
	assert_object(get_viewport().gui_get_focus_owner()).is_same(page.confirm().stay_button())
	page.confirm().stay_button().pressed.emit()
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.ARRIVAL)
	page.skip_button().pressed.emit()
	page.confirm().skip_button().pressed.emit()
	await await_idle_frame()
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.TITLE)
	assert_array(Profile.read(Saves.profile_service()).seen).is_equal(["tutorial"])


func test_the_corner_skip_mid_arrival_writes_the_profile() -> void:
	await _launch()
	_app.arrival.start()
	await await_idle_frame()
	var layer: TutorialLayer = _app.arrival.layer
	assert_bool(layer.skip_button().is_visible_in_tree()).is_true()
	layer.skip_button().pressed.emit()
	layer.confirm().skip_button().pressed.emit()
	await await_idle_frame()
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.TITLE)
	assert_bool(_app.arrival.is_running()).is_false()
	assert_array(Profile.read(Saves.profile_service()).seen).is_equal(["tutorial"])


func test_quitting_part_way_writes_nothing_and_offers_it_again() -> void:
	await _launch()
	_app.arrival.start()
	await _until_prompt()
	await TestInput.tap_key(self, KEY_SPACE)
	_app.free()
	_app = null
	assert_bool(ProfileSeen.exists(Saves.profile_service())).is_false()
	assert_bool(FileAccess.file_exists(Saves.run_service().path())).is_false()
	await _launch()
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.SURNAME)


func test_a_refused_action_changes_nothing_and_marks_the_slip() -> void:
	await _launch()
	_app.arrival.start()
	await _until_prompt()
	var director: TutorialDirector = _app.arrival.director
	assert_int(director.index()).is_equal(0)
	# Calling is not what the first step asks for: a click on Call is refused. (Enter now
	# presses the step's own control, which has the focus.)
	var table: TableScreen = _app.switcher.current() as TableScreen
	await TestInput.point_at(self, table.actions.call_landlord)
	table.actions.call_landlord.grab_focus()
	table.actions.call_landlord.pressed.emit()
	await await_idle_frame()
	await await_idle_frame()
	assert_int(director.index()).is_equal(0)
	assert_int(_app.controller.awaiting()).is_equal(RunController.AWAIT_BID)
	assert_bool(_app.arrival.layer.slip().shows_cross()).is_true()
	# The click took the focus to Call; the refusal gives it back to the step's control, and
	# Call does not glow beside the step's light for the pointer resting on it.
	_check_step_light("refused")


## The whole arrival with the keyboard alone at 1920x1080, then run setup and the
## profile's first save.
func test_the_keyboard_finishes_the_arrival_at_1080() -> void:
	get_tree().root.size = ClipCheck.SIZES[0]
	await _launch()
	var naming: SurnameScreen = _app.switcher.current()
	var surname: String = naming.field().text
	await _past_surname()
	(_app.switcher.current() as ArrivalScreen).sit_in_button().grab_focus()
	await TestInput.tap_key(self, KEY_ENTER)
	await _walk("1080")
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.RUN_SETUP)
	var data: ProfileData = Profile.read(Saves.profile_service())
	assert_array(data.seen).is_equal(["tutorial"])
	var fresh: Dictionary = ProfileData.new().to_dict()
	fresh["seen"] = ["tutorial"]
	fresh["surname"] = surname
	assert_dict(data.to_dict()).is_equal(fresh)
	assert_bool(FileAccess.file_exists(Saves.run_service().path())).is_false()


## Replayed from the title at 1280x800 over a profile with history and a run in progress:
## it ends at the title, and the profile and the run save are byte for byte as they were.
func test_a_replay_at_800_leaves_the_profile_and_run_save_alone() -> void:
	get_tree().root.size = ClipCheck.SIZES[1]
	var data: ProfileData = ProfileData.new()
	data.seen.append("tutorial")
	data.finished_runs = 2
	data.generation = 3
	data.corruption = 27.0
	data.memory.counts["wang"] = PackedFloat64Array([1.0, 2.0, 0.0, 0.0])
	Profile.write(Saves.profile_service(), data)
	await _launch()
	assert_bool(_app.new_run(4242, true)).is_true()
	var run_save: String = FileAccess.get_file_as_string(Saves.run_service().path())
	var profile: String = _profile_bytes()
	assert_str(run_save).is_not_empty()
	var title: TitleScreen = _app.show_screen(ScreenId.TITLE, true)
	await await_idle_frame()
	assert_object(title.replay_button()).is_not_null()
	title.replay_button().pressed.emit()
	await await_idle_frame()
	assert_bool(_app.arrival.is_running()).is_true()
	await _walk("800")
	assert_str(_app.switcher.current_id()).is_equal(ScreenId.TITLE)
	assert_str(FileAccess.get_file_as_string(Saves.run_service().path())).is_equal(run_save)
	assert_str(_profile_bytes()).is_equal(profile)


## The title offers the arrival again only to a profile that has finished or skipped it,
## and Settings no longer does.
func test_only_a_profile_past_the_arrival_is_offered_it_again() -> void:
	await _launch()
	var title: TitleScreen = _app.show_screen(ScreenId.TITLE, true)
	await await_idle_frame()
	assert_object(title.replay_button()).is_null()
	ProfileSeen.mark(Saves.profile_service(), ProfileSeen.TUTORIAL)
	title = _app.show_screen(ScreenId.TITLE, true)
	await await_idle_frame()
	assert_object(title.replay_button()).is_not_null()
	assert_bool(title.replay_button().is_visible_in_tree()).is_true()
	var settings: Control = _app.show_screen(ScreenId.SETTINGS)
	await await_idle_frame()
	for node: Node in settings.find_children("*", "Button", true, false):
		assert_str((node as Button).text).is_not_equal(tr("title.replay_arrival"))


## Plays every step with the keys a player would press, checking the slip at each prompt.
func _walk(where: String) -> void:
	var guard: int = 0
	while _app.arrival.is_running() and guard < 40:
		guard += 1
		await _until_prompt()
		var director: TutorialDirector = _app.arrival.director
		if director == null:
			break
		var step: TutorialStep = director.step()
		_check_slip("%s step %s" % [where, step.id])
		_check_step_light("%s step %s" % [where, step.id])
		await _answer(step)
		await _until_moved(step)
	assert_bool(_app.arrival.is_running()).override_failure_message(where).is_false()


## Answers the step with its keys, the pointer and the focus first put on what it calls,
## where a click would have left them (as tools/playtest.gd leaves them).
func _answer(step: TutorialStep) -> void:
	var clicked: Control = _clicked_for(step)
	if clicked != null:
		await TestInput.point_at(self, clicked)
		# A click takes the focus too.
		clicked.grab_focus()
	match step.action:
		TutorialStep.Action.BID_PASS, TutorialStep.Action.PASS:
			await TestInput.tap_key(self, KEY_SPACE)
		TutorialStep.Action.BID_CALL, TutorialStep.Action.PLAY, TutorialStep.Action.NEED:
			await TestInput.tap_key(self, KEY_ENTER)
		TutorialStep.Action.BUTTON:
			if step.button == "rules":
				await TestInput.tap_key(self, KEY_R)
				await _until_line(step.then_key)
				_check_slip("rules open")
				await TestInput.tap_key(self, KEY_ESCAPE)
			elif not step.via.is_empty():
				await TestInput.tap_key(self, KEY_ENTER)
				await _until_prompt()
				_check_slip("black market")
				await TestInput.tap_key(self, KEY_ENTER)
			else:
				await TestInput.tap_key(self, KEY_ENTER)


## Wang's line after an action stays until the player takes "Got it", by a click or Enter;
## the owner lost the Black Market's line on Resentment to a timer before reading it.
func test_a_follow_up_stays_until_it_is_taken() -> void:
	await _launch()
	_app.arrival.start()
	await _until_prompt()
	var director: TutorialDirector = _app.arrival.director
	var step: TutorialStep = director.step()
	assert_str(step.then_key).is_not_empty()
	await _answer(step)
	var deadline: int = Time.get_ticks_msec() + WAIT_MSEC
	while not director.is_held() and Time.get_ticks_msec() < deadline:
		var table: TableScreen = _app.switcher.current() as TableScreen
		if table != null:
			table.skip_events()
		await await_idle_frame()
	var slip: TutorialSlip = _app.arrival.layer.slip()
	assert_str(slip.line()).is_equal(tr(step.then_key))
	# Timed: the line must still be there longer after it than any beat it was ever held for.
	await get_tree().create_timer(3.0).timeout
	assert_bool(director.is_held()).is_true()
	assert_str(slip.line()).is_equal(tr(step.then_key))
	var go_on: Button = slip.get("go_on")
	assert_object(go_on).is_not_null()
	assert_bool(go_on.is_visible_in_tree()).is_true()
	# While Skip's question is up, Enter answers the question and the line holds.
	var confirm: SkipConfirm = _app.arrival.layer.confirm()
	confirm.ask()
	await await_idle_frame()
	await TestInput.tap_key(self, KEY_ENTER)
	assert_bool(confirm.is_asking()).is_false()
	assert_bool(director.is_held()).is_true()
	# Enter takes it from the keyboard, as A does from a pad.
	await TestInput.tap_key(self, KEY_ENTER)
	assert_bool(director.is_held()).is_false()
	assert_bool(go_on.visible).is_false()


## Waits until the step is done: the director moved past it, or the arrival ended.
func _until_moved(step: TutorialStep) -> void:
	var deadline: int = Time.get_ticks_msec() + WAIT_MSEC
	while Time.get_ticks_msec() < deadline:
		var director: TutorialDirector = _app.arrival.director
		if director == null or director.step() != step:
			return
		await await_idle_frame()


func _until_line(key: String) -> void:
	var deadline: int = Time.get_ticks_msec() + WAIT_MSEC
	while Time.get_ticks_msec() < deadline:
		if _app.arrival.layer.slip().line() == tr(key):
			return
		await await_idle_frame()


## Hurries the table and the follow-ups' beats until a prompt shows.
func _until_prompt() -> void:
	var deadline: int = Time.get_ticks_msec() + WAIT_MSEC
	while Time.get_ticks_msec() < deadline:
		var director: TutorialDirector = _app.arrival.director
		if director == null or director.phase() == TutorialDirector.Phase.PROMPT:
			break
		if director.is_held():
			await await_idle_frame()
			_check_held("follow-up %s" % director.line_key())
			await TestInput.point_at(self, _app.arrival.layer.slip().go_on)
			director.release()
		var table: TableScreen = _app.switcher.current() as TableScreen
		if table != null:
			table.skip_events()
		await await_idle_frame()
	await await_idle_frame()
	await await_idle_frame()


## A follow-up held between steps lights nothing, so it stands by what the next prompt
## will light, clear of it, and always on the screen: in the store the owner's build left
## it where the page before had put it, grown past the screen's foot with "Got it".
func _check_held(where: String) -> void:
	var layer: TutorialLayer = _app.arrival.layer
	var slip: TutorialSlip = layer.slip()
	if not slip.is_visible_in_tree():
		return
	_check_one_light(where)
	var rect: Rect2 = slip.get_global_rect()
	var screen: Rect2 = get_tree().root.get_visible_rect().grow(ClipCheck.SLACK)
	assert_bool(screen.encloses(rect)).override_failure_message(where).is_true()
	var guide: Node = _app.switcher.current()
	var key: String = _app.arrival.director.coming()
	if key.is_empty() or not guide.has_method("tutorial_target"):
		return
	var next: Control = guide.call("tutorial_target", key)
	if next != null and next.is_visible_in_tree():
		var over: bool = rect.intersects(next.get_global_rect())
		assert_bool(over).override_failure_message(where + " next target").is_false()


## On a follow-up "Got it" has the focus and is the one thing lit: no other thing's glow
## and no light round an outline, and the hand on another thing lights nothing more
## (fix 8: Pass and Play kept the step's glow while only "Got it" could be pressed).
func _check_one_light(where: String) -> void:
	var layer: TutorialLayer = _app.arrival.layer
	var go_on: PropButton = layer.slip().go_on
	var focus: Control = get_viewport().gui_get_focus_owner()
	assert_object(focus).override_failure_message(where + " focus").is_same(go_on)
	assert_bool(layer.glow().lit().is_empty()).override_failure_message(where + " light").is_true()
	assert_array(_lit_glows()).override_failure_message(where + " lit").is_equal([go_on.glow()])
	var other: RoomGlow = null
	for found: Node in _app.find_children("*", "RoomGlow", true, false):
		var thing: Control = (found as RoomGlow).thing
		if thing == null or thing == go_on or thing == layer.skip_button():
			continue
		if thing.is_visible_in_tree():
			other = found as RoomGlow
			break
	if other == null:
		return
	other.thing.mouse_entered.emit()
	var hovered: String = "%s hover on %s" % [where, other.thing.name]
	assert_array(_lit_glows()).override_failure_message(hovered).is_equal([go_on.glow()])
	other.thing.mouse_exited.emit()


## What a player clicks for step, as tools/tutorial_walk.gd does: at the table the control
## for its action, elsewhere what it calls.
func _clicked_for(step: TutorialStep) -> Control:
	var table: TableScreen = _app.switcher.current() as TableScreen
	if table == null:
		return _called_control()
	var by_action: Dictionary[TutorialStep.Action, Control] = {
		TutorialStep.Action.BID_CALL: table.actions.call_landlord,
		TutorialStep.Action.BID_PASS: table.actions.decline,
		TutorialStep.Action.PASS: table.actions.pass_turn,
		TutorialStep.Action.PLAY: table.actions.play,
		TutorialStep.Action.NEED: table.need_panel.declare_button(),
	}
	return by_action.get(step.action, _called_control())


## The control the step under way calls on the screen shown, which takes the focus as the
## step starts; null for none that can.
func _called_control() -> Control:
	var director: TutorialDirector = _app.arrival.director
	var screen: Node = _app.switcher.current()
	if director == null or screen == null:
		return null
	var guide: Object = screen
	if screen is TableScreen:
		guide = (screen as TableScreen).tutorial
	var key: String = director.highlight()
	if key == "begin":
		return _app.arrival.layer.begin_button()
	if key.is_empty() or not guide.has_method("tutorial_target"):
		return null
	var control: Control = guide.call("tutorial_target", key)
	if control == null or not control.is_visible_in_tree():
		return null
	if not control is Button:
		var inside: Control = null
		for found: Node in control.find_children("*", "Button", true, false):
			if (found as Button).is_visible_in_tree():
				inside = found as Control
				break
		control = inside
	if control == null or control.focus_mode == Control.FOCUS_NONE:
		return null
	return control


## While a step calls a thing its light is the only one, with the pointer where the last
## click left it: the lit glows are the called things', the hand's cursor and the focus on
## what the step calls, the focus is on it where it can take it, and nothing that is off is
## lit (fix 9: a refused Play kept the focus and glowed beside the step's Pass).
func _check_step_light(where: String) -> void:
	var called: Control = _called_control()
	if called != null:
		var focus: Control = get_viewport().gui_get_focus_owner()
		assert_object(focus).override_failure_message(where + " focus").is_same(called)
	for glow: RoomGlow in _lit_glows():
		var named: String = "%s lit %s" % [where, glow.thing.name]
		var button: BaseButton = glow.thing as BaseButton
		assert_bool(button != null and button.disabled).override_failure_message(named).is_false()
		# Beside the called things only a card under the cursor, or the control the step
		# calls lit by its own focus, as a store's tag inside the card the step lights.
		var allowed: bool = glow.is_called() or glow.thing is CardView or glow.thing == called
		assert_bool(allowed).override_failure_message(named).is_true()


## Every glow lit on a thing in view.
func _lit_glows() -> Array[RoomGlow]:
	var lit: Array[RoomGlow] = []
	for found: Node in _app.find_children("*", "RoomGlow", true, false):
		var glow: RoomGlow = found as RoomGlow
		if glow.thing != null and glow.thing.is_visible_in_tree() and glow.lit():
			lit.append(glow)
	return lit


## The slip shows Wang's line clear of the lit target and of the hand, on screen, in dark
## type 20 px or more. At the table it also keeps clear of what a step teaches from: the
## prompt with the play's sum, the buttons, the trick and the place the score is counted.
func _check_slip(where: String) -> void:
	var layer: TutorialLayer = _app.arrival.layer
	var slip: TutorialSlip = layer.slip()
	assert_bool(slip.is_visible_in_tree()).override_failure_message(where).is_true()
	assert_int(slip.text_size()).override_failure_message(where).is_greater_equal(LEAST_TYPE)
	var label: Label = slip.find_children("*", "Label", true, false)[0]
	var ink: float = label.get_theme_color("font_color").get_luminance()
	assert_float(ink).override_failure_message(where).is_less(DARK_INK)
	var rect: Rect2 = slip.get_global_rect()
	var screen: Rect2 = get_tree().root.get_visible_rect().grow(ClipCheck.SLACK)
	assert_bool(screen.encloses(rect)).override_failure_message(where).is_true()
	var target: Rect2 = layer.glow().lit_area()
	assert_bool(target.has_area()).override_failure_message(where + " light").is_true()
	assert_bool(rect.intersects(target)).override_failure_message(where + " target").is_false()
	# Declare and the report's way on lie on cream paper, where the light is the amber.
	var on_paper: bool = _app.arrival.director.highlight() in ["declare", "continue"]
	var amber: bool = layer.glow().on_paper
	assert_bool(amber).override_failure_message(where + " paper light").is_equal(on_paper)
	var table: TableScreen = _app.switcher.current() as TableScreen
	if table != null:
		# The hand, and the brigade notice on the wall behind the table.
		for hand: Rect2 in table.tutorial.tutorial_avoid():
			assert_bool(rect.intersects(hand)).override_failure_message(where + " hand").is_false()
		var sheet: CheatSheet = table.cheat_sheet
		if not sheet.visible:
			var pile: Control = table.pile
			var moments: TableMoments = table.moments
			var kept: Dictionary[String, Rect2] = {
				"prompt": table.actions.slip_rect(),
				"buttons": table.actions.things_rect(),
			}
			# The claim sheet lies over the trick's place, and the tally's, once a round is
			# over: no play is scored while it is up.
			if not table.need_panel.visible:
				kept["trick"] = pile.get_global_rect()
				kept["score"] = moments.sequence.room()
			for piece: String in kept:
				var over: bool = rect.intersects(kept[piece])
				assert_bool(over).override_failure_message("%s %s" % [where, piece]).is_false()
			# The empty Cadre board is put away under the slip, and Skip clears the ledger.
			var board: Control = table.board
			assert_bool(board.visible).override_failure_message(where + " board").is_false()
			var ledger: Control = table.ledger
			var paper: Rect2 = (ledger.get_parent() as Control).get_global_rect()
			var skip: bool = layer.skip_button().get_global_rect().intersects(paper)
			assert_bool(skip).override_failure_message(where + " skip on ledger").is_false()
	var store: StoreScreen = _app.switcher.current() as StoreScreen
	if store != null:
		# Wang's slip is the only explanation on screen while the arrival runs.
		assert_bool(store.slip.visible).override_failure_message(where + " detail").is_false()
		# A thing standing in the room glows in its own shape, wider and with no hand on
		# it, and no frame is drawn round it (the owner's playtest of 2026-11-29). A card or
		# a tag lies on cream paper, where that gold does not show: it keeps the frame.
		var lit: Control = store.tutorial_target(_app.arrival.director.highlight())
		if lit != null:
			var prop: bool = lit is PropButton or lit is RoomDoor
			var glows: Array[Node] = lit.find_children("*", "RoomGlow", true, false)
			assert_array(glows).override_failure_message(where + " glow").is_not_empty()
			for glow: Node in glows:
				var called: bool = (glow as RoomGlow).is_called()
				assert_bool(called).override_failure_message(where + " called").is_equal(prop)
			var framed: bool = layer.glow().framed
			assert_bool(framed).override_failure_message(where + " frame").is_equal(not prop)


## The table names the brigade notice among what the slip must keep clear of.
func test_the_table_names_the_notice_to_keep_clear_of() -> void:
	await _launch()
	await _past_surname()
	_app.arrival.start()
	await _until_prompt()
	var table: TableScreen = _app.switcher.current()
	var notice: bool = table.tutorial.tutorial_avoid().any(
		func(rect: Rect2) -> bool: return rect.size.is_equal_approx(DreadDressing.notice_at().size)
	)
	assert_bool(notice).is_true()
