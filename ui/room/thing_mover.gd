class_name ThingMover
extends RefCounted
## Plays a ThingMotion on its clock and passes each pose to a callback that draws the thing.
## A use plays once from the start and a repeat restarts it; a held motion runs toward its end
## or back from its current point. With reduced motion it jumps to the end state.

## Meta key under which the node keeps the playing tween.
const META: StringName = &"thing_mover"

## The motion playing or last played.
var kind: ThingMotion.Kind = ThingMotion.Kind.STAMP
## Progress through the motion's clock, from 0 to 1.
var clock: float = 1.0
## Strength of a toy's answer.
var strength: float = 1.0
var _node: Node
var _apply: Callable
var _tween: Tween = null


## `node` owns the tween; `apply` receives each ThingPose.
func _init(node: Node, apply: Callable) -> void:
	_node = node
	_apply = apply


## Plays `motion` once from the start.
func play(motion: ThingMotion.Kind) -> void:
	kind = motion
	if UiMotion.reduced() or not _node.is_inside_tree():
		at(motion, 1.0)
		return
	_run(0.0, 1.0)


## Runs a held `motion` from its current point toward its end, or back to rest if `is_on` is
## false.
func hold(motion: ThingMotion.Kind, is_on: bool) -> void:
	var target: float = 1.0 if is_on else 0.0
	if motion != kind:
		clock = 0.0
	kind = motion
	if UiMotion.reduced() or not _node.is_inside_tree():
		at(motion, target)
		return
	if is_equal_approx(clock, target) and not is_running():
		return
	_run(clock, target)


## Stops the motion and shows `motion` at point `t` of its clock.
func at(motion: ThingMotion.Kind, t: float) -> void:
	UiMotion.end(_tween)
	kind = motion
	_step(t)


## True while the motion plays.
func is_running() -> bool:
	return _tween != null and _tween.is_valid() and _tween.is_running()


## True while a held motion is at its end or moving toward it.
func is_held() -> bool:
	return ThingMotion.is_held(kind) and clock > 0.0


func _run(start: float, target: float) -> void:
	var seconds: float = ThingMotion.TIMES[kind] * absf(target - start)
	_step(start)
	_tween = UiMotion.hold(_node, META, _node.create_tween())
	_tween.tween_method(_step, start, target, maxf(seconds, 0.001))


func _step(t: float) -> void:
	clock = t
	_apply.call(ThingMotion.pose(kind, t, strength))
