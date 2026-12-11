class_name MeterMemory
extends RefCounted
## What the table last showed of each meter, for the run it showed it in (fix 22), so a
## table built again, back from the store, the summary or a menu, can play a change it was
## not open for. It knows one run at a time, by the run's view: a new run, or a run loaded
## again, has nothing to compare, and its table shows the meters at once.

static var _run: WeakRef = null
static var _shown: Dictionary[String, float] = {}


## Notes that the table shows value for meter in run.
static func note(run: RunView, meter: String, value: float) -> void:
	if not MeterMemory._is(run):
		_run = weakref(run)
		_shown.clear()
	_shown[meter] = value


## What the table last showed of meter in run, or NAN when it showed none of it.
static func last(run: RunView, meter: String) -> float:
	if not MeterMemory._is(run):
		return NAN
	return _shown.get(meter, NAN)


static func _is(run: RunView) -> bool:
	return run != null and _run != null and _run.get_ref() == run
