class_name RoomAnswer
extends RefCounted
## How a thing on a page built as a room answers the hand (ADR 0044): a frame tips toward
## it from its foot, a clipboard swings on its nail and a price tag on its string, and each
## comes back to rest. Nothing moves by itself, and under reduced motion nothing moves.
## Every motion is the thing's own tween, held on it, so a second ends the first.

## Where a thing keeps the tween that swings it.
const SWING_META: StringName = &"room_swing"
## Each beat of a swing, as a share of the first: out, back past the middle, and to rest.
const SWINGS: Array[float] = [1.0, -0.55, 0.25, 0.0]
## Where a frame tips from: the middle of its foot.
const FOOT: Vector2 = Vector2(0.5, 1.0)
## Where a clipboard hangs from: the middle of its top.
const NAIL: Vector2 = Vector2(0.5, 0.0)
## Where a tag hangs from: its eyelet.
const EYELET: Vector2 = Vector2(0.06, 0.5)


## The frame panel, drawn with box, tips toward the hand while it or its button is hovered
## or has the focus, and its shadow lengthens.
static func tips(panel: Control, box: RoomBox, button: Control) -> void:
	_pivot(panel, FOOT)
	# Its scale is its own answer's, so a page's entrance only fades it.
	panel.set_meta(UiMotion.LIFTS, true)
	panel.set_meta(UiMotion.LIFT_SCALE, RoomKit.ROOM.tip_scale)
	for trigger: Control in [panel, button] as Array[Control]:
		trigger.mouse_entered.connect(_tip.bind(panel, box, true))
		trigger.focus_entered.connect(_tip.bind(panel, box, true))
		trigger.mouse_exited.connect(_settle.bind(panel, box, button))
		trigger.focus_exited.connect(_settle.bind(panel, box, button))


## thing swings once by degrees about pivot, a share of its size, whenever trigger is
## hovered or takes the focus.
static func swings(thing: Control, trigger: Control, pivot: Vector2, degrees: float) -> void:
	_pivot(thing, pivot)
	thing.set_meta(UiMotion.LIFTS, true)
	# A lambda, since a trigger may swing two things: a clipboard and the tag on it.
	var swing: Callable = func() -> void: _swing(thing, degrees)
	trigger.mouse_entered.connect(swing)
	trigger.focus_entered.connect(swing)


## A price tag that swings on its string when it is hovered or takes the focus.
static func swings_tag(button: Control, trigger: Control) -> void:
	swings(button, trigger, EYELET, RoomKit.ROOM.tag_swing)


## Puts a thing that answers the hand back upright, turning about its own middle, for an
## act that moves it: a purchase flown away, a document filed.
static func centre(thing: Control) -> void:
	for key: StringName in [SWING_META, UiMotion.TWEEN_META] as Array[StringName]:
		if thing.has_meta(key):
			var running: Tween = thing.get_meta(key)
			UiMotion.end(running)
	thing.rotation = 0.0
	thing.scale = Vector2.ONE
	_pivot(thing, Vector2(0.5, 0.5))


static func _pivot(thing: Control, share: Vector2) -> void:
	thing.pivot_offset = Vector2.ZERO
	thing.pivot_offset_ratio = share


static func _tip(panel: Control, box: RoomBox, tipped: bool) -> void:
	if tipped:
		Audio.fill(AudioEvents.MOTION_HOVER)
	if UiMotion.reduced():
		panel.scale = Vector2.ONE
		return
	var room: StoreRoom = RoomKit.ROOM
	var to: float = 1.0 if tipped else 0.0
	var shown: Callable = func(lift: float) -> void:
		panel.scale = Vector2.ONE * lerpf(1.0, room.tip_scale, lift)
		box.lift = lift
		panel.queue_redraw()
	var tween: Tween = UiMotion.hold(panel, UiMotion.TWEEN_META, panel.create_tween())
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_method(shown, box.lift, to, room.tip_time)


## Back to rest, unless the button still has the focus or the pointer is still on the frame.
static func _settle(panel: Control, box: RoomBox, button: Control) -> void:
	if not panel.is_inside_tree():
		return
	var pointed: bool = panel.get_global_rect().has_point(panel.get_global_mouse_position())
	if not button.has_focus() and not pointed:
		_tip(panel, box, false)


static func _swing(thing: Control, degrees: float) -> void:
	Audio.fill(AudioEvents.MOTION_HOVER)
	if UiMotion.reduced():
		return
	var tween: Tween = UiMotion.hold(thing, SWING_META, thing.create_tween())
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for share: float in SWINGS:
		var beat: float = RoomKit.ROOM.swing_time / SWINGS.size()
		tween.tween_property(thing, "rotation", deg_to_rad(degrees) * share, beat)
