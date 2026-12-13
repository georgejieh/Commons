extends GdUnitTestSuite
## Pressing with the pointer leaves no glow or focus behind: a clicked Pass is not lit when
## the player's next turn comes, and nothing else in the action bar is. Pressing from the
## keys starts the focus at the same place each turn. The hand's hover lights a prop only
## once the pointer moves over it again, so a pointer left resting where it pressed lights
## nothing.

## Seeds tried for a turn where the player follows a play and may pass.
const SEEDS: Array[int] = [3, 5, 7, 11, 13, 17, 19, 23]
const WAIT_SECONDS: float = 60.0
## Pointer position away from every control on the desk.
const AWAY: Vector2 = Vector2(700.0, 500.0)

var _app: App
var _table: TableScreen
var _driver: ControllerScript = ControllerScript.new()


func before_test() -> void:
	AppKit.fresh_saves(self)
	Settings.set_value(UiMotion.SETTING, true)
	_app = AppKit.make(self)


func after_test() -> void:
	Settings.set_value(UiMotion.SETTING, false)
	Saves.run_service().delete()


## Plays the run to a turn where the player follows a play and may pass, and opens the table
## there.
func _to_a_pass() -> bool:
	for seed_value: int in SEEDS:
		_app.new_run(seed_value)
		for _step: int in 400:
			var view: SeatView = _app.controller.table.seat_view()
			var following: bool = view != null and view.public.current_play != null
			var mine: bool = _app.controller.awaiting() == RunController.AWAIT_PLAY
			if mine and following and _app.controller.table.pass_refusal().is_empty():
				_table = _app.show_screen(ScreenId.TABLE, true)
				await await_idle_frame()
				await _settle()
				return true
			if not _driver.act(_app.controller):
				break
	return false


func _settle() -> void:
	await TestWait.until(self, _table.player.is_idle, "the table's events", WAIT_SECONDS)
	await await_idle_frame()


## Waits for the player's next turn to play or bid, answering other prompts through the
## controller.
func _next_turn() -> void:
	var asks: Array[int] = [RunController.AWAIT_PLAY, RunController.AWAIT_BID]
	for _step: int in 40:
		await _settle()
		if _app.controller.awaiting() in asks:
			return
		if not _driver.act(_app.controller):
			return


func _things() -> Array[PropButton]:
	var actions: ActionBar = _table.actions
	return [
		actions.play,
		actions.pass_turn,
		actions.sit_out,
		actions.hint,
		actions.sort,
		actions.rules,
		actions.call_landlord,
		actions.decline,
		actions.play_on,
		_table.hud.menu,
	]


## Names of the props that are glowing or holding the focus.
func _lit_or_held() -> Array[String]:
	var found: Array[String] = []
	for thing: PropButton in _things():
		if thing.is_visible_in_tree() and (thing.glow().lit() or thing.has_focus()):
			found.append(thing.text)
	return found


func _pointer(at: Vector2, down: Variant = null) -> void:
	var screen_pos: Vector2 = get_tree().root.get_final_transform() * at
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = screen_pos
	motion.global_position = screen_pos
	Input.parse_input_event(motion)
	if down != null:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = bool(down)
		click.position = screen_pos
		click.global_position = screen_pos
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if bool(down) else 0
		Input.parse_input_event(click)
	Input.flush_buffered_events()
	await await_idle_frame()


func _key(action: String) -> void:
	var event: InputEventKey = InputMap.action_get_events(action)[0] as InputEventKey
	for down: bool in [true, false]:
		var key: InputEventKey = event.duplicate() as InputEventKey
		key.pressed = down
		Input.parse_input_event(key)
		Input.flush_buffered_events()
	await await_idle_frame()


func test_a_clicked_pass_is_not_lit_on_the_next_turn() -> void:
	assert_bool(await _to_a_pass()).is_true()
	assert_array(_lit_or_held()).is_empty()
	var mug: PropButton = _table.actions.pass_turn
	var at: Vector2 = mug.get_global_transform_with_canvas() * (mug.size / 2.0)
	await _pointer(at)
	# The hand's hover lights the button under the pointer.
	assert_bool(mug.glow().lit()).is_true()
	await _pointer(at, true)
	await _pointer(at, false)
	assert_bool(mug.has_focus()).is_false()
	await _pointer(AWAY)
	await _next_turn()
	assert_array(_lit_or_held()).override_failure_message("%s" % [_lit_or_held()]).is_empty()


## Waits for the player's next turn on which Pass is offered, leaving the pointer in place.
func _next_pass() -> bool:
	for _turn: int in 12:
		await _next_turn()
		var mine: bool = _app.controller.awaiting() == RunController.AWAIT_PLAY
		if mine and not _table.actions.pass_turn.disabled:
			return true
		if not _driver.act(_app.controller):
			return false
	return false


func test_a_pointer_resting_on_pass_does_not_light_it_on_the_next_turn() -> void:
	assert_bool(await _to_a_pass()).is_true()
	var mug: PropButton = _table.actions.pass_turn
	var at: Vector2 = mug.get_global_transform_with_canvas() * (mug.size / 2.0)
	# Pressed at its middle and left there, as a hand does.
	await _pointer(at)
	await _pointer(at, true)
	await _pointer(at, false)
	assert_bool(await _next_pass()).is_true()
	await await_idle_frame()
	assert_array(_lit_or_held()).override_failure_message("%s" % [_lit_or_held()]).is_empty()
	assert_bool(mug.shows_open()).is_false()
	# The first motion over the button lights it.
	await _pointer(at + Vector2(2.0, 0.0))
	assert_bool(mug.glow().lit()).is_true()


func test_the_keys_start_each_turn_where_the_first_did() -> void:
	assert_bool(await _to_a_pass()).is_true()
	await _pointer(AWAY)
	var first: Control = get_viewport().gui_get_focus_owner()
	# Focus Pass and press it from the keys, as a keyboard player would.
	_table.actions.pass_turn.grab_focus()
	await _key("ui_accept")
	await _next_turn()
	assert_object(get_viewport().gui_get_focus_owner()).is_same(first)
	assert_array(_lit_or_held()).override_failure_message("%s" % [_lit_or_held()]).is_empty()
