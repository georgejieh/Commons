class_name TestInput
extends RefCounted
## Simulated player input for tests. Presses go through Input as down then up, and the suite
## then waits two frames for the effects.


## Presses and releases key `code`.
static func tap_key(suite: GdUnitTestSuite, code: Key) -> void:
	for down: bool in [true, false]:
		var key: InputEventKey = InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		Input.parse_input_event(key)
		Input.flush_buffered_events()
	await _settle(suite)


## Presses and releases a gamepad button.
static func tap_pad(suite: GdUnitTestSuite, button: JoyButton) -> void:
	for down: bool in [true, false]:
		var pad: InputEventJoypadButton = InputEventJoypadButton.new()
		pad.button_index = button
		pad.pressed = down
		Input.parse_input_event(pad)
		Input.flush_buffered_events()
	await _settle(suite)


## Sends `event` into the suite's viewport, with its position in viewport pixels. A mouse
## event reaches the control under it; any other reaches the focused control.
static func push(suite: GdUnitTestSuite, event: InputEvent) -> void:
	suite.get_viewport().push_input(event, true)


## Moves the pointer to the centre of `control` and waits a frame.
static func point_at(suite: GdUnitTestSuite, control: Control) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	var middle: Vector2 = control.get_global_rect().get_center()
	motion.position = control.get_viewport().get_canvas_transform() * middle
	motion.global_position = motion.position
	push(suite, motion)
	await suite.await_idle_frame()


## Presses the visible button under `root` with label `text`, failing `suite` if there is
## none.
static func press(suite: GdUnitTestSuite, root: Node, text: String) -> void:
	for button: Node in root.find_children("*", "BaseButton", true, false):
		if button is Button and (button as Button).text == text:
			if (button as Button).is_visible_in_tree():
				(button as Button).pressed.emit()
				return
	suite.fail("No button reads %s" % text)


static func _settle(suite: GdUnitTestSuite) -> void:
	await suite.await_idle_frame()
	await suite.await_idle_frame()
