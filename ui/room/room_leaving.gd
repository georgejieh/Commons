class_name RoomLeaving
extends Control
## Transition out of a room page: the page scales toward the exit while light or darkness
## fills the screen, then the next screen is shown. Any press ends it at once, and it ends
## only once. Under reduced motion or "No flashes" the page cuts straight to the next screen.

## The page being left.
var _page: Control
## Called once when the transition ends.
var _then: Callable
var _fill: ColorRect = ColorRect.new()
var _into: Color
var _tween: Tween = null
var _over: bool = false


## Leaves `page` toward `origin` (a point on it), fading to `fade_color`, then calls
## `on_finished` once at the end, or immediately when motion is reduced or flashes are off.
static func go(page: Control, origin: Vector2, fade_color: Color, on_finished: Callable) -> void:
	if UiMotion.reduced() or bool(Settings.value(DreadLayers.NO_FLASH_SETTING)):
		on_finished.call()
		return
	var leaving: RoomLeaving = RoomLeaving.new()
	leaving._page = page
	leaving._then = on_finished
	page.add_child(leaving)
	leaving._play(origin, fade_color)


## Colour of the light from the door: warm at stage 0, sickening as the village decays.
static func light() -> Color:
	var room: StoreRoom = RoomKit.ROOM
	return room.daylight.lerp(room.spoiled_light, BowlGrime.wear())


func _ready() -> void:
	z_index = ScreenKit.LAYER_SHEET
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fill)
	_fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Any press ends the transition and is consumed.
func _input(event: InputEvent) -> void:
	var pressed: bool = event.is_pressed() and not event.is_echo()
	if pressed and not event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()
		finish()


## Freezes the transition at `share` of its way, from 0 to 1; finish() ends it.
func hold(share: float) -> void:
	UiMotion.end(_tween)
	_pose(share)


## Runs the finish callback now, if it has not already run.
func finish() -> void:
	if _over:
		return
	_over = true
	UiMotion.end(_tween)
	_then.call()


func _play(origin: Vector2, fade_color: Color) -> void:
	_page.pivot_offset_ratio = Vector2.ZERO
	_page.pivot_offset = origin
	_into = fade_color
	_pose(0.0)
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_method(_pose, 0.0, 1.0, RoomKit.ROOM.leave_time)
	_tween.tween_callback(finish)


## Scales the page and fills the screen as at `share` of the way out.
func _pose(share: float) -> void:
	_page.scale = Vector2.ONE * lerpf(1.0, RoomKit.ROOM.leave_scale, share)
	_fill.color = Color(_into, share)
