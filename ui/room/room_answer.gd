class_name RoomAnswer
extends RefCounted
## Hover and focus reactions for props in a room: a frame tips from its foot, a clipboard
## or price tag swings, and each returns to rest. Nothing moves under reduced motion. Each
## tween is stored on its node, so a second call replaces the first.

## Metadata key holding a prop's swing tween.
const SWING_META: StringName = &"room_swing"
## Rotation at each beat of a swing as a share of the first: out, back past the middle, rest.
const SWINGS: Array[float] = [1.0, -0.55, 0.25, 0.0]
## Pivot of a tipping frame, as a share of its size: the middle of its foot.
const FOOT: Vector2 = Vector2(0.5, 1.0)
## Pivot of a clipboard: the middle of its top.
const NAIL: Vector2 = Vector2(0.5, 0.0)
## Pivot of a price tag: its eyelet.
const EYELET: Vector2 = Vector2(0.06, 0.5)


## Makes frame `panel`, drawn with `box`, tip toward the pointer while it or `button` is
## hovered or focused, lengthening its shadow.
static func tips(panel: Control, box: RoomBox, button: Control) -> void:
	_pivot(panel, FOOT)
	# The scale belongs to the tip, so a page entrance only fades the panel.
	panel.set_meta(UiMotion.LIFTS, true)
	panel.set_meta(UiMotion.LIFT_SCALE, RoomKit.ROOM.tip_scale)
	for trigger: Control in [panel, button] as Array[Control]:
		trigger.mouse_entered.connect(_tip.bind(panel, box, true))
		trigger.focus_entered.connect(_tip.bind(panel, box, true))
		trigger.mouse_exited.connect(_settle.bind(panel, box, button))
		trigger.focus_exited.connect(_settle.bind(panel, box, button))


## Makes `prop` swing once by `degrees` about `pivot` (a share of its size) whenever
## `trigger` is hovered or focused.
static func swings(prop: Control, trigger: Control, pivot: Vector2, degrees: float) -> void:
	_pivot(prop, pivot)
	prop.set_meta(UiMotion.LIFTS, true)
	# A lambda, since a trigger may swing two props: a clipboard and its tag.
	var swing: Callable = func() -> void: _swing(prop, degrees)
	trigger.mouse_entered.connect(swing)
	trigger.focus_entered.connect(swing)


## Makes a price tag `button` swing on its string when `trigger` is hovered or focused.
static func swings_tag(button: Control, trigger: Control) -> void:
	swings(button, trigger, EYELET, RoomKit.ROOM.tag_swing)


## Stops `prop`'s motion and resets it upright with its pivot at the centre, before another
## animation moves it.
static func centre(prop: Control) -> void:
	for key: StringName in [SWING_META, UiMotion.TWEEN_META] as Array[StringName]:
		if prop.has_meta(key):
			var running: Tween = prop.get_meta(key)
			UiMotion.end(running)
	prop.rotation = 0.0
	prop.scale = Vector2.ONE
	_pivot(prop, Vector2(0.5, 0.5))


static func _pivot(prop: Control, share: Vector2) -> void:
	prop.pivot_offset = Vector2.ZERO
	prop.pivot_offset_ratio = share


static func _tip(panel: Control, box: RoomBox, is_tipped: bool) -> void:
	if is_tipped:
		Audio.fill(AudioEvents.MOTION_HOVER)
	if UiMotion.reduced():
		panel.scale = Vector2.ONE
		return
	var room: StoreRoom = RoomKit.ROOM
	var target: float = 1.0 if is_tipped else 0.0
	var apply_lift: Callable = func(lift: float) -> void:
		panel.scale = Vector2.ONE * lerpf(1.0, room.tip_scale, lift)
		box.lift = lift
		panel.queue_redraw()
	var tween: Tween = UiMotion.hold(panel, UiMotion.TWEEN_META, panel.create_tween())
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_method(apply_lift, box.lift, target, room.tip_time)


## Returns to rest unless the button still has focus or the pointer is still on the frame.
static func _settle(panel: Control, box: RoomBox, button: Control) -> void:
	if not panel.is_inside_tree():
		return
	var is_pointed: bool = panel.get_global_rect().has_point(panel.get_global_mouse_position())
	if not button.has_focus() and not is_pointed:
		_tip(panel, box, false)


static func _swing(prop: Control, degrees: float) -> void:
	Audio.fill(AudioEvents.MOTION_HOVER)
	if UiMotion.reduced():
		return
	var tween: Tween = UiMotion.hold(prop, SWING_META, prop.create_tween())
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for share: float in SWINGS:
		var beat: float = RoomKit.ROOM.swing_time / SWINGS.size()
		tween.tween_property(prop, "rotation", deg_to_rad(degrees) * share, beat)
