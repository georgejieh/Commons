class_name WalkBase
extends RefCounted
## State and helpers shared by every part of the playtest walk (tools/playtest.gd): the app,
## clicks, keys, waiting, frame capture and failure counts, all static so parts share them.
## Private game members are reached only through member(), invoke() and assign(). A failure
## prints "MISS <reason>"; a click that did nothing prints "MISCLICK <reason>".

## Seconds a frame waits for count-ups and entrances, which run on the clock, to finish.
const SETTLE_SECONDS: float = 1.8
## Seconds the layout audit waits between recording positions and checking them, so a node
## that is still moving is detected and skipped.
const LOOK_SECONDS: float = 0.1
## Seconds between pictures of a moment in motion.
const SNAP_SECONDS: float = 0.22
## Longest wait, in real seconds, for something the table does. Generous because headless
## and software-rendered runs differ in speed.
const WAIT_SECONDS: float = 20.0
## Where a card in the fan is clicked: GRIP_X pixels from its left edge, on the strip the
## next card leaves visible, at GRIP_HEIGHT of its height. The last card is clicked at its
## middle.
const GRIP_X: float = 24.0
const GRIP_HEIGHT: float = 0.45
## The last corruption stage, at which the walk captures worn visuals.
const LAST_STAGE: int = 9

static var tree: SceneTree
static var app: Node
## The folder frames are saved in; none are saved without a window.
static var out: String = ""
static var headless: bool = false
static var options: ToolOptions
static var shots: int = 0
static var misses: int = 0
static var layout_found: int = 0
## True while the walk's last input was a key, so a control may keep keyboard focus.
static var keyed: bool = false
## Round results already dismissed (by banner and count) and the won and lost frames taken.
static var result_seen: Dictionary[String, bool] = {}
static var _audit: RefCounted = null


## Starts a walk, setting where frames are saved and whether a window exists to capture them.
static func begin(walk_tree: SceneTree, frames_out: String, walk_options: ToolOptions) -> void:
	tree = walk_tree
	out = frames_out
	options = walk_options
	headless = DisplayServer.get_name() == "headless"


## Returns the member `name` of `object`, failing the walk if it has none.
static func member(object: Object, name: String) -> Variant:
	if object == null or not (name in object):
		_missing(object, name)
		return null
	return object.get(name)


## Returns the controller's view `name` (texts, figures, table, items, store or seats),
## failing the walk if it has none.
static func view(controller: Object, name: String) -> Object:
	return member(controller, name)


## Calls method `name` of `object` with `arguments`, failing the walk if it has none.
static func invoke(object: Object, name: String, arguments: Array = []) -> Variant:
	if object == null or not object.has_method(name):
		_missing(object, name)
		return null
	return object.callv(name, arguments)


## Sets member `name` of `object` to `value`, failing the walk if it has none.
static func assign(object: Object, name: String, value: Variant) -> void:
	if object == null or not (name in object):
		_missing(object, name)
		return
	object.set(name, value)


## Checks the screen for layout faults (tools/layout_audit.gd) and prints each new one as a
## LAYOUT line under the frame's name. Nodes that moved within LOOK_SECONDS are skipped. A
## finding is reported, not counted as a failure.
static func audit_layout(name: String) -> void:
	if _audit == null:
		var script: GDScript = load("res://tools/layout_audit.gd")
		_audit = script.new()
	_audit.call("look", tree.root)
	await tree.create_timer(LOOK_SECONDS).timeout
	var found: PackedStringArray = _audit.call("check", tree.root)
	for line: String in found:
		print("LAYOUT %s %s" % [name, line])
	layout_found += found.size()


static func _missing(object: Object, name: String) -> void:
	var holder: String = "null"
	if object != null:
		var script: Script = object.get_script()
		holder = object.get_class() if script == null else script.resource_path
	print("MISS NO MEMBER %s ON %s" % [name, holder])
	push_error("the walk reached %s on %s, which has none" % [name, holder])
	misses += 1


## Returns the run's controller.
func _controller() -> Object:
	return app.get("controller")


## Returns the run's loop.
func _loop() -> RunLoop:
	return _controller().call("run_loop")


func _current() -> Node:
	var switcher: Object = app.get("switcher")
	return switcher.call("current")


func _screen_id() -> String:
	var switcher: Object = app.get("switcher")
	return switcher.call("current_id")


## Returns the table part named `part` (a method or member of the screen), or null when the
## screen is not the table.
func _part(part: String) -> Object:
	var screen: Node = _current()
	if screen == null or not is_instance_valid(screen) or screen.get("player") == null:
		return null
	if screen.has_method(part):
		return screen.call(part)
	return member(screen, part)


## True once all the table's events have played, or when the table is not on screen.
func _idle() -> bool:
	var events: Object = _part("player")
	return events == null or bool(events.call("is_idle"))


## Saves `snapshot` as the run's save and resumes it, restoring the run and its record after
## the walk staged a sandbox.
func _restore(snapshot: Dictionary) -> void:
	var saves: Object = tree.root.get_node("Saves").call("run_service")
	saves.call("save", snapshot, ContentStamp.extras())
	app.call("resume_to_screen")
	await _frames(30)


## Waits until `overlay`, an opened envelope, stops animating.
func _settled(overlay: Object) -> void:
	if overlay == null:
		return
	if not await _until(func() -> bool: return not bool(overlay.call("is_busy"))):
		_fail("ENVELOPE NEVER SETTLED")


func _fail(reason: String) -> void:
	print("MISS %s" % reason)
	misses += 1


## Reports a click or key press that had no effect.
func _misclick(reason: String) -> void:
	print("MISCLICK %s" % reason)
	misses += 1


func _expect(condition: bool, failure: String) -> void:
	if not condition:
		_fail(failure)


func _frames(count: int) -> void:
	for _frame: int in count:
		await tree.process_frame


## Waits until `ready` returns true, for at most `seconds` of real time, and returns whether
## it did. `ready` should look up its nodes on each call, since a new round may free them.
## A round result that blocks the way is dismissed, as a player would.
func _until(ready: Callable, seconds: float = WAIT_SECONDS) -> bool:
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while ready.is_valid() and not bool(ready.call()):
		if Time.get_ticks_msec() > deadline:
			return false
		await _let_result_go()
		await _frames(1)
	if not ready.is_valid():
		_fail("WAIT LOST ITS SUBJECT")
		return false
	return true


## Dismisses a round result banner with a click on the table. The first won and first lost
## banners are captured first. If no click dismisses it, reports a misclick and presses
## Enter. Returns true if a banner was present.
func _let_result_go() -> bool:
	var moments: Object = _part("moments")
	var banner: Object = null if moments == null else member(moments, "result")
	if banner == null or not bool(banner.call("can_let_go")):
		return false
	var result_key: String = "%d:%d" % [banner.get_instance_id(), int(banner.get("stood"))]
	if result_seen.has(result_key):
		return false
	result_seen[result_key] = true
	var callout: Object = member(moments, "callout")
	var won: bool = str(callout.call("shown_word")) == tr("callout.won").to_upper()
	var frame: String = "table_round_won" if won else "table_round_lost"
	if not result_seen.has(frame):
		result_seen[frame] = true
		await _shot(frame)
	for share: Vector2 in [Vector2(0.5, 0.5), Vector2(0.2, 0.5), Vector2(0.8, 0.5)]:
		var at: Vector2 = tree.root.get_visible_rect().size * share
		await _mouse_move(at, 0)
		if tree.root.gui_get_hovered_control() == banner:
			await _mouse_button(at, true)
			await _mouse_button(at, false)
			break
	if bool(banner.call("can_let_go")):
		_misclick("no click let the round's result go")
		await _press_key(KEY_ENTER)
	return true


## Moves the pointer to `at` and clicks with the left button. Every event carries the device
## id that Godot 4.7 gives a real mouse or keyboard.
func _mouse_click(at: Vector2) -> void:
	await _mouse_move(at, 0)
	await _mouse_button(at, true)
	await _mouse_button(at, false)


func _mouse_move(at: Vector2, mask: int) -> void:
	keyed = false
	var move: InputEventMouseMotion = InputEventMouseMotion.new()
	move.position = at
	move.button_mask = mask
	move.device = InputEvent.DEVICE_ID_MOUSE
	tree.root.push_input(move, true)
	await _frames(1)


func _mouse_button(at: Vector2, pressed: bool) -> void:
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.device = InputEvent.DEVICE_ID_MOUSE
	click.pressed = pressed
	click.position = at
	click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	tree.root.push_input(click, true)
	await _frames(1)


## Presses and releases `key`.
func _press_key(key: Key) -> void:
	keyed = true
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = key
		event.device = InputEvent.DEVICE_ID_KEYBOARD
		event.physical_keycode = key
		event.pressed = pressed
		tree.root.push_input(event, true)
		await _frames(2)


## Rests the pointer over the centre of `control`.
func _hover(control: Control) -> void:
	await _mouse_move(control.get_global_transform_with_canvas() * (control.size / 2.0), 0)
	await _frames(5)


## Moves the pointer to canvas position `at`. Rich text finds the word under the pointer
## from the engine's mouse position, not the event's position, so this also warps the mouse.
func _point_at(at: Vector2) -> void:
	var move: InputEventMouseMotion = InputEventMouseMotion.new()
	move.position = tree.root.get_final_transform() * at
	move.global_position = move.position
	move.device = InputEvent.DEVICE_ID_MOUSE
	tree.root.warp_mouse(at)
	Input.parse_input_event(move)


## Clicks the centre of `button`; fails the walk if it is null, hidden or disabled.
func _press(button: Button) -> void:
	if button == null or not button.is_visible_in_tree() or button.disabled:
		var named: String = "(none)" if button == null else "'%s'" % button.text
		_fail("NO BUTTON %s to press" % named)
		return
	await _mouse_click(button.get_global_transform_with_canvas() * (button.size / 2.0))


## Presses the first button inside `node`.
func _press_in(node: Node) -> void:
	var buttons: Array[Node] = node.find_children("*", "Button", true, false)
	await _press(null if buttons.is_empty() else buttons[0] as Button)


## Returns the visible button under `node` whose text is `text`, or null.
func _button_in(node: Node, text: String) -> Button:
	for child: Node in node.find_children("*", "Button", true, false):
		var button: Button = child as Button
		if button.text == text and button.is_visible_in_tree():
			return button
	return null


## Presses the visible button under `node` whose text is `text`; fails the walk if none.
func _press_text_in(node: Node, text: String) -> void:
	var button: Button = _button_in(node, text)
	if button == null:
		_fail("NO BUTTON '%s'" % text)
		return
	await _press(button)


## Presses the current screen's button labelled `text` and waits for what it opens.
func _click_button_with_text(text: String) -> void:
	await _frames(5)
	var page: Node = _current()
	var button: Button = _button_in(page, text)
	if button == null:
		_fail("NO BUTTON '%s'" % text)
		return
	await _press(button)
	await _frames(20)
	# A page built as a room takes a moment to leave, so wait for it.
	if not await _until(func() -> bool: return not _is_leaving(page)):
		_fail("'%s' NEVER LEFT ITS PAGE" % text)


## True while `page` is still the current screen and is playing its leave animation.
func _is_leaving(page: Node) -> bool:
	if not is_instance_valid(page) or page != _current():
		return false
	for child: Node in page.get_children():
		if child.has_method("hold") and child.has_method("finish"):
			return true
	return false


## Presses the current screen's first visible, enabled button.
func _click_first_button() -> void:
	for child: Node in _current().find_children("*", "Button", true, false):
		var button: Button = child as Button
		if button.is_visible_in_tree() and not button.disabled:
			await _press(button)
			return
	_fail("NO BUTTON to press on %s" % _screen_id())


## Clicks the visible strip of the card with id `card_id` in the hand fan.
func _click_card(table: Node, card_id: int) -> void:
	var views: Array = member(member(table, "hand_view"), "_views")
	for index: int in views.size():
		var card_view: Control = views[index]
		if card_view.get("card_id") != card_id:
			continue
		var grip: float = GRIP_X if index < views.size() - 1 else card_view.size.x / 2.0
		var grip_point: Vector2 = Vector2(grip, card_view.size.y * GRIP_HEIGHT)
		await _mouse_click(card_view.get_global_transform_with_canvas() * grip_point)
		return
	_misclick("card %d not in the fan" % card_id)


## Captures a frame of a moment in motion after a short delay, without waiting for the
## screen to settle.
func _snap(name: String) -> void:
	await tree.create_timer(SNAP_SECONDS).timeout
	await _picture(name)


## Captures a frame once the screen has settled, after a layout audit.
func _shot(name: String) -> void:
	await tree.create_timer(SETTLE_SECONDS).timeout
	await audit_layout(name)
	await _picture(name)


## Counts and names a frame and saves it when there is a window. A frame that cannot be
## saved fails the walk.
func _picture(name: String) -> void:
	shots += 1
	var named: String = "%02d_%s" % [shots, name]
	print("FRAME %s" % named)
	if headless:
		return
	await RenderingServer.frame_post_draw
	var image: Image = tree.root.get_texture().get_image()
	if ToolFiles.save_png(image, out.path_join(named + ".png")) != OK:
		_fail("FRAME %s NOT SAVED" % named)
