class_name DeskToy
extends RefCounted
## A loose prop on the desk that answers a click or tap with a small motion and does nothing
## else. It takes no focus, shows no glow and only turns and squashes the prop, so it ends
## where it began. With reduced motion nothing moves.

## Meta key under which a prop stores its toy.
const META: StringName = &"desk_toy"
## Number of grains the sack lets fall.
const GRAINS: int = 4
## How far below the sack's foot the grains land, in pixels.
const GRAIN_FALL: float = 10.0
## Share of the motion's clock by which the grains have landed.
const GRAIN_LANDED: float = 0.6
## Colour of the grains.
const GRAIN_COLOR: Color = Color(0.83, 0.68, 0.36)

## Plays the motion.
var mover: ThingMover
## The motion it answers with.
var kind: ThingMotion.Kind
## How strongly it answers when touched; for the sack, 0 lets no grain fall.
var strength: Callable = Callable()
var _thing: Control
## The prop's rotation at rest; a pencil lies turned on its side.
var _rest_turn: float = 0.0
var _rest_pivot: Vector2 = Vector2.ZERO
## Control the sack's grains are drawn on, or null for any other prop.
var _grains: Control = null


func _init(thing: Control, motion: ThingMotion.Kind) -> void:
	_thing = thing
	kind = motion
	_rest_turn = thing.rotation
	_rest_pivot = thing.pivot_offset
	thing.mouse_filter = Control.MOUSE_FILTER_STOP
	thing.focus_mode = Control.FOCUS_NONE
	thing.gui_input.connect(_on_input)
	# The prop's own parts pass a click on to it, as the booklet's cover does.
	for part: Node in thing.find_children("*", "Control", true, false):
		var piece: Control = part as Control
		if piece.mouse_filter == Control.MOUSE_FILTER_STOP:
			piece.mouse_filter = Control.MOUSE_FILTER_PASS
	mover = ThingMover.new(thing, _take_pose)
	if motion == ThingMotion.Kind.SQUEEZE:
		_grains = Control.new()
		_grains.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_grains.set_anchors_preset(Control.PRESET_FULL_RECT)
		_grains.draw.connect(_draw_grains)
		thing.add_child(_grains)


## Makes `thing` a toy that answers with `motion`, and stores the toy on it as meta.
static func make(thing: Control, motion: ThingMotion.Kind) -> DeskToy:
	var toy: DeskToy = DeskToy.new(thing, motion)
	thing.set_meta(META, toy)
	return toy


## How strongly a meter's prop answers a touch: in the meter's top band the sack lets no grain
## fall (0) and the box rattles twice as hard.
static func meter_strength(bar: ProgressBar, is_sack: bool) -> float:
	var bands: MeterBands = (
		RunDefaults.METERS.famine if is_sack else RunDefaults.METERS.denunciation
	)
	var is_top_band: bool = bar.value >= bands.high
	if is_sack:
		return 0.0 if is_top_band else 1.0
	return 2.0 if is_top_band else 1.0


## The prop that answers, for tests and the walks.
func target() -> Control:
	return _thing


## The prop's rest rotation, for tests.
func rest_turn() -> float:
	return _rest_turn


## Plays the motion from the start, as when touched.
func poke() -> void:
	mover.strength = float(strength.call()) if strength.is_valid() else 1.0
	mover.play(kind)


## Holds the motion at share `t` of its clock, for tests and frames.
func at(t: float) -> void:
	mover.strength = float(strength.call()) if strength.is_valid() else 1.0
	mover.at(kind, t)


func _on_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	var pressed: bool = (
		(click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT)
		or (touch != null and touch.pressed)
	)
	if pressed:
		poke()
		_thing.accept_event()


func _take_pose(pose: ThingPose) -> void:
	_thing.pivot_offset = _rest_pivot if pose.is_rest() else _thing.size * pose.pivot
	_thing.rotation = _rest_turn + pose.turn
	_thing.scale = pose.squash
	if _grains != null:
		_grains.queue_redraw()


## Draws the grains falling from the sack's mouth to the rack beside its foot, where they lie
## until the squeeze ends; none when the strength is 0.
func _draw_grains() -> void:
	var t: float = mover.clock
	if t <= 0.0 or t >= 1.0 or mover.strength <= 0.0:
		return
	var sack_size: Vector2 = _thing.size
	var fall_progress: float = minf(t / GRAIN_LANDED, 1.0)
	for index: int in GRAINS:
		var x: float = sack_size.x * (0.3 + 0.13 * float(index))
		var start_y: float = sack_size.y * 0.35
		var end_y: float = sack_size.y + GRAIN_FALL * (0.4 + 0.2 * float(index % 3))
		var y: float = lerpf(start_y, end_y, fall_progress * fall_progress)
		_grains.draw_circle(Vector2(x, y), 2.0, GRAIN_COLOR)
