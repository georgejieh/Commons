class_name DeskToy
extends RefCounted
## A loose thing on the desk that answers a click or a tap with a small motion of its own
## and does nothing else (ADR 0046's amendment of 2026-12-05): the paperweight rocks, the
## pencil is tapped, the grain sack is squeezed and lets a few grains fall, the suggestion
## box rattles, the calendar's leaf lifts, the coupon booklet riffles. It takes no focus
## and shows no glow, and what lies over it (a card, a control) is hit first. Each motion
## only turns and squashes the thing, so ends exactly where it began; under reduced motion
## nothing moves.

## Where the thing keeps its toy.
const META: StringName = &"desk_toy"
## How many grains the sack lets fall.
const GRAINS: int = 4
## How far below the sack's foot the grains land, in pixels.
const GRAIN_FALL: float = 10.0
## The share of the clock by which the grains have landed.
const GRAIN_LANDED: float = 0.6
## The grains' colour.
const GRAIN_COLOR: Color = Color(0.83, 0.68, 0.36)

## Plays the motion.
var mover: ThingMover
## The motion it answers with.
var kind: ThingMotion.Kind
## How strongly it answers when touched; for the sack, 0 lets no grain fall.
var strength: Callable = Callable()
var _thing: Control
## How the thing lies at rest: a pencil lies turned on its side.
var _rest_turn: float = 0.0
var _rest_pivot: Vector2 = Vector2.ZERO
## Where the sack's grains are drawn, or null for any other thing.
var _grains: Control = null


func _init(thing: Control, motion: ThingMotion.Kind) -> void:
	_thing = thing
	kind = motion
	_rest_turn = thing.rotation
	_rest_pivot = thing.pivot_offset
	thing.mouse_filter = Control.MOUSE_FILTER_STOP
	thing.focus_mode = Control.FOCUS_NONE
	thing.gui_input.connect(_on_input)
	# What the thing is made of hands a click on to it, as the booklet's cover does.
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


## Makes thing a toy that answers with motion, and keeps the toy on it.
static func make(thing: Control, motion: ThingMotion.Kind) -> DeskToy:
	var toy: DeskToy = DeskToy.new(thing, motion)
	thing.set_meta(META, toy)
	return toy


## How a meter's thing answers a touch: in its top band the sack lets no grain fall (0)
## and the box rattles twice as hard.
static func meter_strength(bar: ProgressBar, sack: bool) -> float:
	var bands: MeterBands = RunDefaults.METERS.famine if sack else RunDefaults.METERS.denunciation
	var top: bool = bar.value >= bands.high
	if sack:
		return 0.0 if top else 1.0
	return 2.0 if top else 1.0


## The thing that answers, for tests and the walks.
func target() -> Control:
	return _thing


## How the thing lies at rest, turned, for tests.
func rest_turn() -> float:
	return _rest_turn


## Touched: plays its motion from the start.
func poke() -> void:
	mover.strength = float(strength.call()) if strength.is_valid() else 1.0
	mover.play(kind)


## Holds the motion at share t of its clock, for the tests and the frames.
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


## The grains fall from the sack's mouth to the rack beside its foot and lie there until
## the squeeze ends; none once the sack is nearly empty.
func _draw_grains() -> void:
	var t: float = mover.clock
	if t <= 0.0 or t >= 1.0 or mover.strength <= 0.0:
		return
	var tall: Vector2 = _thing.size
	var fall: float = minf(t / GRAIN_LANDED, 1.0)
	for index: int in GRAINS:
		var x: float = tall.x * (0.3 + 0.13 * float(index))
		var from: float = tall.y * 0.35
		var to: float = tall.y + GRAIN_FALL * (0.4 + 0.2 * float(index % 3))
		var y: float = lerpf(from, to, fall * fall)
		_grains.draw_circle(Vector2(x, y), 2.0, GRAIN_COLOR)
