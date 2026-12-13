extends GdUnitTestSuite
## Every pressable item in both shop rooms glows behind itself, in its own shape, while the
## hand or focus is on it, and nothing draws a box round it.

const SEED: int = 4242
const REFORMS: Array[String] = [
	"supply_cooperative",
	"work_point_reform",
	"enlarged_committee",
	"grain_reserve",
	"couriers_bag",
	"unplanned_economy",
]

var _app: App


func before_test() -> void:
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	_app.new_run(SEED)
	var driver: ControllerScript = ControllerScript.new()
	driver.play_to(self, _app.controller, RunController.AWAIT_SET_OVER)
	_app.controller.finish_set()
	_app.controller.run_loop().state.coupons = 60
	_app.controller.reseal_book()


func after_test() -> void:
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", false)
	ArtStages.stage_override = -1
	Saves.run_service().delete()


func _open(screen_id: String = ScreenId.STORE) -> StoreScreen:
	var store: StoreScreen = _app.show_screen(screen_id, true)
	await await_idle_frame()
	await await_idle_frame()
	return store


func _hold(reforms: Array[String]) -> void:
	var state: RunState = _app.controller.run_loop().state
	state.reforms.assign(reforms)
	_app.controller.reseal_book()


## Every pressable item in both rooms (tags on prints and Directives, shelf items and
## labels, the door, counter stands, rail slips) glows while hovered or focused, at every
## text size, art stage and under reduced motion, and its focus draws no box.
func test_every_pressable_thing_glows_and_draws_no_box() -> void:
	_hold(REFORMS)
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen_id: String in [ScreenId.STORE, ScreenId.BLACK_MARKET]:
			_check_glows(await _open(screen_id), "%s text %d" % [screen_id, level])
	Settings.set_value(TextSize.SETTING, 0)
	Settings.set_value("reduced_motion", true)
	for stage: int in [0, 4, 9]:
		ArtStages.stage_override = stage
		_check_glows(await _open(), "stage %d, reduced motion" % stage)


func _check_glows(store: StoreScreen, context: String) -> void:
	var things: Array[Control] = []
	for node: Node in store.find_children("*", "Button", true, false):
		var button: Button = node as Button
		var tagged: bool = button.get_theme_stylebox("normal") is RoomBox
		if button.is_visible_in_tree() and (button is PropButton or button is RoomDoor or tagged):
			things.append(button)
	var strip: ReformStrip = store.reform_stall.strip
	for index: int in strip.held_count():
		things.append(strip.tag(index))
	assert_bool(things.has(store.shelf.door)).override_failure_message(context).is_true()
	assert_int(things.size()).override_failure_message(context).is_greater(8)
	var elsewhere: Control = Control.new()
	elsewhere.focus_mode = Control.FOCUS_ALL
	store.add_child(elsewhere)
	elsewhere.grab_focus()
	for pressable: Control in things:
		var message: String = "%s %s" % [context, pressable.name]
		var glow: Control = _glow_of(pressable)
		assert_object(glow).override_failure_message(message + " has no glow").is_not_null()
		if glow == null:
			continue
		assert_bool(glow.show_behind_parent).override_failure_message(message).is_true()
		# A button draws its focus style over itself; a slip on the rail draws none.
		var box: StyleBox = pressable.get_theme_stylebox("focus") if pressable is Button else null
		(
			assert_bool(box == null or box is StyleBoxEmpty)
			. override_failure_message(message + " draws a box for its focus")
			. is_true()
		)
		var off: bool = pressable is BaseButton and (pressable as BaseButton).disabled
		assert_bool(glow.call("lit")).override_failure_message(message + " at rest").is_false()
		pressable.mouse_entered.emit()
		assert_bool(glow.call("lit")).override_failure_message(message + " hovered").is_equal(
			not off
		)
		pressable.mouse_exited.emit()
		pressable.grab_focus()
		assert_bool(glow.call("lit")).override_failure_message(message + " focused").is_equal(
			not off
		)
		elsewhere.grab_focus()
		assert_bool(glow.call("lit")).override_failure_message(message + " after").is_false()
	elsewhere.queue_free()


func _glow_of(pressable: Control) -> Control:
	# Identified by what it answers to, not its class, so this reads on a tree that has none.
	for child: Node in pressable.get_children(true):
		if child is Control and child.has_method("lit") and child.has_method("copies"):
			return child as Control
	return null
