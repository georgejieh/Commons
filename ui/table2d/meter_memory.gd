class_name MeterMemory
extends RefCounted
## Remembers the last value the table showed for each meter in one run, so a rebuilt table
## can animate changes that happened while it was closed. Only one run is tracked, by its
## view; a new or reloaded run has nothing to compare.

static var _run: WeakRef = null
static var _shown: Dictionary[String, float] = {}


## Records that the table shows `value` for `meter` in `run`.
static func note(run: RunView, meter: String, value: float) -> void:
	if not MeterMemory._is(run):
		_run = weakref(run)
		_shown.clear()
	_shown[meter] = value


## The value last shown for `meter` in `run`, or NAN if none.
static func last(run: RunView, meter: String) -> float:
	if not MeterMemory._is(run):
		return NAN
	return _shown.get(meter, NAN)


static func _is(run: RunView) -> bool:
	return run != null and _run != null and _run.get_ref() == run
