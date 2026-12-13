class_name TweenWatch
extends RefCounted
## Finds the tweens a test started: those running now that were not in an earlier snapshot,
## compared by identity.


## Returns the running tweens of `tree` that are not in `earlier`.
static func running_since(tree: SceneTree, earlier: Array[Tween]) -> Array[Tween]:
	var running: Array[Tween] = []
	for tween: Tween in tree.get_processed_tweens():
		if tween.is_valid() and tween.is_running() and not earlier.has(tween):
			running.append(tween)
	return running
