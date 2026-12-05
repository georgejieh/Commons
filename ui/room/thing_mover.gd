class_name ThingMover
extends RefCounted
## Plays a thing's motion (ThingMotion) on its clock and hands each pose to whatever
## draws the thing. A use plays once from the start, and a second use restarts it; a held
## motion runs toward its end or back from where it is. Nothing waits on it. Under reduced
## motion it shows the end at once. at() holds any point of the clock, for the tests and
## the frames the lead reads motion from.

## Where the node keeps the tween that plays the motion.
const META: StringName = &"thing_mover"

## The motion playing or last played.
var kind: ThingMotion.Kind = ThingMotion.Kind.STAMP
## How far through its clock it is, from 0 to 1.
var clock: float = 1.0
## How strongly a toy answers.
var strength: float = 1.0
var _node: Node
var _apply: Callable
var _tween: Tween = null


## node owns the tween; apply takes each ThingPose.
func _init(node: Node, apply: Callable) -> void:
	_node = node
	_apply = apply


## Plays kind once from the start.
func play(motion: ThingMotion.Kind) -> void:
	kind = motion
	if UiMotion.reduced() or not _node.is_inside_tree():
		at(motion, 1.0)
		return
	_run(0.0, 1.0)


## Runs a held motion toward its end, or back to rest when on is false, from where it is.
func hold(motion: ThingMotion.Kind, on: bool) -> void:
	var to: float = 1.0 if on else 0.0
	if motion != kind:
		clock = 0.0
	kind = motion
	if UiMotion.reduced() or not _node.is_inside_tree():
		at(motion, to)
		return
	if is_equal_approx(clock, to) and not is_running():
		return
	_run(clock, to)


## Holds the motion at share t of its clock and stops it there.
func at(motion: ThingMotion.Kind, t: float) -> void:
	UiMotion.end(_tween)
	kind = motion
	_step(t)


## True while the motion plays.
func is_running() -> bool:
	return _tween != null and _tween.is_valid() and _tween.is_running()


## True while a held motion is held, or on its way there.
func is_held() -> bool:
	return ThingMotion.is_held(kind) and clock > 0.0


func _run(from: float, to: float) -> void:
	var seconds: float = ThingMotion.TIMES[kind] * absf(to - from)
	_step(from)
	_tween = UiMotion.hold(_node, META, _node.create_tween())
	_tween.tween_method(_step, from, to, maxf(seconds, 0.001))


func _step(t: float) -> void:
	clock = t
	_apply.call(ThingMotion.pose(kind, t, strength))
