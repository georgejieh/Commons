extends WalkBase
## The playtest's --tutorial mode. Starts with no profile, enters a surname at the register (a
## village name is refused first, then a seal is clicked and stamped), asks to skip on the
## Arrival page and stays, then plays every arrival step with real clicks on the highlighted
## control. Takes a frame at each prompt, after a refused action and at run setup. A step that
## does not advance counts as a misclick.

## Longest time in seconds a step may take to appear or to be completed. The arrival has its
## own pacing, slower than the table's.
const STEP_SECONDS: float = 30.0
## Frames to wait after a click for the arrival to respond.
const CLICK_FRAMES: int = 4
## Most steps the walk takes before it fails the arrival as never ending.
const MOST_STEPS: int = 40
## Corruption stages the register is also shown at, as the store's room is.
const STAGES: Array[int] = [4, 9]
## The widest name the register's line takes: twelve of its widest letters.
const LONGEST_NAME: String = "Wmwmwmwmwmwm"

var clicks: int = 0

var _refused: bool = false
## True once the pause menu has been opened over a table step and a frame taken.
var _paused: bool = false
## The surname picked on the surname page, which the profile's first save must contain.
var _surname: String = ""


## Plays the arrival until it reaches run setup or fails.
func run(folder: String) -> void:
	var saves: Node = tree.root.get_node("Saves")
	saves.call("use_run_path", folder + WalkProfile.RUN_FILE)
	for service: Object in [saves.call("run_service"), saves.call("profile_service")]:
		service.call("delete")
	# A first launch shows the content note; the tool's own settings may hold it as seen.
	tree.root.get_node("Settings").call("set_value", App.CONTENT_NOTE_SEEN, false)
	app = (load("res://ui/main.tscn") as PackedScene).instantiate()
	app.set("demo", true)
	tree.root.add_child(app)
	await _frames(20)
	_expect(_screen_id() == ScreenId.CONTENT_NOTE, "NO CONTENT NOTE ON A FIRST LAUNCH")
	await _shot("tutorial_content_note")
	var notice: Object = _current().call("notice")
	await _press(notice.get("go_on"))
	await _frames(20)
	_expect(_screen_id() == ScreenId.SURNAME, "NO SURNAME PAGE WITH NO PROFILE")
	await _surname_page()
	_clicked(_screen_id() == ScreenId.ARRIVAL, "no Arrival page after the surname page")
	await _shot("tutorial_arrival")
	await _skip_asked()
	await _press(_current().call("sit_in_button"))
	await _frames(20)
	var arrival: Object = app.get("arrival")
	var guard: int = 0
	while bool(arrival.call("is_running")) and guard < MOST_STEPS:
		guard += 1
		if not await _reach_prompt():
			_misclick("no prompt after step %d" % _index())
			break
		var step: Resource = _director().call("step")
		await _shot("tutorial_step_%s" % step.get("id"))
		if not _paused and _screen_id() == ScreenId.TABLE:
			await _pause_over_step()
		if not _refused and int(step.get("action")) == TutorialStep.Action.PLAY:
			await _try_refused()
		await _take(step)
		if not await _until(func() -> bool: return _moved_past(step), STEP_SECONDS):
			_misclick("step %s did not advance" % step.get("id"))
			break
	if await _until(func() -> bool: return _screen_id() == ScreenId.RUN_SETUP, STEP_SECONDS):
		await _shot("tutorial_run_setup")
	else:
		_misclick("the arrival did not end at run setup")
	var first: ProfileData = Profile.read(saves.call("profile_service"))
	var seen: Array = first.seen
	_expect(seen == ["tutorial"], "THE PROFILE'S FIRST SAVE IS %s" % str(seen))
	_expect(first.surname == _surname, "THE PROFILE HOLDS SURNAME %s" % first.surname)


## Walks the register: hovers a seal, enters a village family's name, which the page must
## refuse, shows the longest name the line takes, draws a lot from the cup, reopens the content
## note from its slip, then clicks a seal and seals its name with the stamp to reach the
## Arrival page. Takes a frame at each.
func _surname_page() -> void:
	await _shot("surname_page")
	await _register_stages()
	var page: Node = _current()
	var seals: Array = page.call("seals")
	await _hover(seals[0])
	await _shot("surname_seal_hovered")
	var field: LineEdit = page.call("field")
	_type(field, tr("villager.wang"))
	await _press(page.call("confirm_button"))
	await _frames(4)
	var refused: bool = not str(page.call("note")).is_empty() and _screen_id() == ScreenId.SURNAME
	_clicked(refused, "a village surname was taken")
	await _shot("surname_refused")
	_type(field, LONGEST_NAME)
	await _shot("surname_longest")
	var cup: Button = page.call("random_button")
	await _press(cup)
	_clicked(bool(cup.call("shows_open")), "the cup drew no lot")
	await _shot("surname_cup_drawn")
	await _reopen_note(page)
	var seal: Button = seals[int(seals.size() / 2.0)]
	await _press(seal)
	clicks += 1
	_surname = field.text
	_clicked(_surname == seal.get("surname"), "the seal left %s" % _surname)
	await _stamp_held(page)
	await _press(page.call("confirm_button"))
	# The page moves on once the stamp is back on its pad.
	await _until(func() -> bool: return _screen_id() == ScreenId.ARRIVAL)
	await _frames(10)


## Puts `typed` on the register's line as the keyboard would, so the page answers it.
func _type(field: LineEdit, typed: String) -> void:
	field.text = typed
	field.text_changed.emit(typed)


## Builds the register again at each of STAGES' art, takes a frame of each, then at the stage
## in force.
func _register_stages() -> void:
	var previous_stage: int = ArtStages.stage_override
	for stage: int in STAGES:
		ArtStages.stage_override = stage
		app.call("reopen")
		await _frames(10)
		await _shot("surname_stage_%d" % stage)
	ArtStages.stage_override = previous_stage
	app.call("reopen")
	await _frames(10)


## Opens the content note from its slip on the register, takes a frame, and puts it back.
func _reopen_note(page: Node) -> void:
	await _press(page.call("note_button"))
	await _frames(20)
	var desk: Object = page.call("desk")
	var notice: Control = desk.get("notice")
	_clicked(notice.visible, "the slip opened no note")
	await _shot("surname_note_again")
	await _press(notice.get("go_on"))
	await _frames(20)
	_clicked(not notice.visible, "Continue left the note open")


## Holds the stamp on its way to the line, where it strikes, and on its way back with the
## name's seal mark left behind, takes a frame of each, then lets it stand again.
func _stamp_held(page: Node) -> void:
	var stamp: Object = page.call("confirm_button")
	var desk: Object = page.call("desk")
	var book: Object = desk.get("book")
	var carry: Object = desk.get("carry")
	stamp.set("thing_away", true)
	carry.call("hold_at", 0.5)
	await _shot("surname_stamp_carried")
	carry.call("hold_at", 1.0)
	await _shot("surname_stamp_lands")
	carry.call("hold_at", 1.6)
	book.set("sealed", true)
	await _shot("surname_stamp_lifts")
	carry.call("hold_at", 0.0)
	stamp.set("thing_away", false)
	book.set("sealed", false)


## Asks to skip the arrival from its page, takes a frame of the question, and stays.
func _skip_asked() -> void:
	await _press(_current().call("skip_button"))
	await _frames(10)
	var confirm: Object = _current().call("confirm")
	_clicked(bool(confirm.call("is_asking")), "Skip asked nothing")
	await _shot("tutorial_skip_confirm")
	await _press(confirm.call("stay_button"))
	await _frames(10)
	_clicked(not bool(confirm.call("is_asking")), "Stay left the question up")


## Tries a disallowed action once: Pass while a play is required. The step must not advance.
func _try_refused() -> void:
	_refused = true
	var before: int = _index()
	var actions: Object = _current().get("actions")
	await _press(actions.get("pass_turn"))
	await _frames(4)
	await _shot("tutorial_refused")
	var held: bool = (
		_index() == before and _director().call("phase") == TutorialDirector.Phase.PROMPT
	)
	_clicked(held, "refused moved")


## Opens the pause menu over the first table step, then closes it with Resume. The step must
## be unchanged.
func _pause_over_step() -> void:
	_paused = true
	var before: int = _index()
	var table: Node = _current()
	var hud: Object = member(table, "hud")
	await _press(hud.get("menu"))
	await _frames(20)
	await _shot("tutorial_paused")
	await _press_text_in(member(table, "pause"), tr("pause.resume"))
	await _frames(20)
	_clicked(_index() == before and _prompting(), "the step moved under the pause menu")


## Completes the step by clicking the control it highlights.
func _take(step: Resource) -> void:
	var action: int = int(step.get("action"))
	var actions: Object = null
	if _screen_id() == ScreenId.TABLE:
		actions = _current().get("actions")
	match action:
		TutorialStep.Action.BID_CALL:
			await _press(actions.get("call_landlord"))
		TutorialStep.Action.BID_PASS:
			await _press(actions.get("decline"))
		TutorialStep.Action.PASS:
			await _press(actions.get("pass_turn"))
		TutorialStep.Action.NEED:
			var panel: Object = _current().get("need_panel")
			await _press(panel.call("declare_button"))
		TutorialStep.Action.PLAY:
			await _play(step, actions)
		_:
			await _button(step, actions)


## Selects the highlighted cards, then presses Play.
func _play(step: Resource, actions: Object) -> void:
	var hand: Object = app.get("hand")
	hand.call("clear")
	await _frames(2)
	for card_id: int in step.get("cards"):
		await _click_card(_current(), card_id)
		clicks += 1
		if not bool(hand.call("is_selected", card_id)):
			_misclick("step %s card %d" % [step.get("id"), card_id])
	await _frames(2)
	await _press(actions.get("play"))


func _button(step: Resource, actions: Object) -> void:
	var named: String = step.get("button")
	match named:
		"rules":
			await _press(actions.get("rules"))
			await _until(func() -> bool: return _slip_line() == tr(step.get("then_key")))
			await _shot("tutorial_rules_open")
			var sheet: Object = member(_current(), "cheat_sheet")
			await _press(sheet.call("close_button"))
		"begin":
			await _press(_layer().call("begin_button"))
		_:
			if not String(step.get("via")).is_empty():
				await _press(_target_button(step.get("via")))
				await _frames(20)
				await _until(func() -> bool: return _screen_id() == step.get("screen"))
				await _frames(10)
			await _press(_target_button(step.get("highlight")))


## Returns the button inside the screen's tutorial target for `key`.
func _target_button(key: String) -> Button:
	var target: Control = _current().call("tutorial_target", key)
	if target == null:
		_fail("NO BUTTON for %s" % key)
		return null
	if target is Button:
		return target as Button
	for found: Node in target.find_children("*", "Button", true, false):
		return found as Button
	return null


func _director() -> Object:
	var arrival: Object = app.get("arrival")
	return arrival.get("director")


func _layer() -> Control:
	var arrival: Object = app.get("arrival")
	return arrival.get("layer")


func _index() -> int:
	var director: Object = _director()
	return -1 if director == null else int(director.call("index"))


## Waits for the next prompt, pressing "Got it" on each follow-up and dismissing round results,
## which stay until dismissed. Returns false if no prompt appears in time.
func _reach_prompt() -> bool:
	var deadline: int = Time.get_ticks_msec() + int(STEP_SECONDS * 1000.0)
	while not _prompting():
		if Time.get_ticks_msec() > deadline:
			return false
		var slip: Object = _layer().call("slip")
		var go_on: Button = slip.get("go_on")
		if go_on.is_visible_in_tree():
			await _shot("tutorial_follow_up_%d" % _index())
			await _press(go_on)
		await _let_result_go()
		await _frames(1)
	return true


func _prompting() -> bool:
	var director: Object = _director()
	return director != null and int(director.call("phase")) == TutorialDirector.Phase.PROMPT


func _moved_past(step: Resource) -> bool:
	var director: Object = _director()
	return director == null or director.call("step") != step


func _slip_line() -> String:
	var slip: Object = _layer().call("slip")
	return slip.call("line")


## Clicks, then waits for the arrival to respond.
func _mouse_click(screen_position: Vector2) -> void:
	await super(screen_position)
	await _frames(CLICK_FRAMES)


## Records a misclick unless `held` is true.
func _clicked(held: bool, failure: String) -> void:
	if not held:
		_misclick(failure)
