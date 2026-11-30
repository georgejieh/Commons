class_name RoomLeaving
extends Control
## Going out of a room, seen (ADR 0044): the page is pushed toward the way out while the
## light from it, or the dark, fills the screen, and then the next screen is served. What
## the press asked for was done on the press; any press while this plays ends it at once,
## and it ends once. Under reduced motion or "No flashes" there is no moment at all: the
## page cuts straight across, so neither ever sees a screen fill with light.

## The page whose way out this is.
var _page: Control
## What is served when it is over.
var _then: Callable
var _fill: ColorRect = ColorRect.new()
var _into: Color
var _tween: Tween = null
var _over: bool = false


## Leaves page through a point of it into a colour, then calls then: once, at the end, or
## at once when motion is reduced or flashes are off.
static func go(page: Control, through: Vector2, into: Color, then: Callable) -> void:
	if UiMotion.reduced() or bool(Settings.value(DreadLayers.NO_FLASH_SETTING)):
		then.call()
		return
	var made: RoomLeaving = RoomLeaving.new()
	made._page = page
	made._then = then
	page.add_child(made)
	made._play(through, into)


## The light from the door: warm at stage 0, and spoiled as the village is.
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


## A press of anything ends it; it goes no further than here.
func _input(event: InputEvent) -> void:
	var pressed: bool = event.is_pressed() and not event.is_echo()
	if pressed and not event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()
		finish()


## Holds the moment at share of its way, from 0 to 1, for a picture; finish() ends it.
func hold(share: float) -> void:
	UiMotion.end(_tween)
	_pose(share)


## Serves what comes next now, if it was not already.
func finish() -> void:
	if _over:
		return
	_over = true
	UiMotion.end(_tween)
	_then.call()


func _play(through: Vector2, into: Color) -> void:
	_page.pivot_offset_ratio = Vector2.ZERO
	_page.pivot_offset = through
	_into = into
	_pose(0.0)
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_method(_pose, 0.0, 1.0, RoomKit.ROOM.leave_time)
	_tween.tween_callback(finish)


## The page pushed into and the screen filled, as at share of the way out.
func _pose(share: float) -> void:
	_page.scale = Vector2.ONE * lerpf(1.0, RoomKit.ROOM.leave_scale, share)
	_fill.color = Color(_into, share)
