class_name SoakDriver
extends BalanceDriver
## One soak run: a balance harness run that saves through the real SaveService after every
## command and boundary. At every Set's end it reloads the save into a new controller, which
## must hold the same state and await the same input, and continues from it.
## Any counted fault in `faults` fails the run.

## Faults counted during the run.
var faults: SoakFaults = SoakFaults.new()

var _log: SoakLog
## Bot actions refused by earlier run loops, which the current loop's count omits.
var _refused_before: int = 0
## True from a resume at a Set's end until the run moves on.
var _resumed: bool = false


func _init(strategy: BalanceStrategy, stake: int, run_log: SoakLog, folder: String) -> void:
	super(strategy, stake)
	_log = run_log
	saves = SaveService.for_run(folder.path_join("run.json"))


## Plays the run for `seed_value` like the harness, saving and resuming, and fails it on any
## counted fault.
func play(seed_value: int) -> BalanceResult:
	saves.delete()
	_log.take_into(SoakFaults.new())
	super(seed_value)
	var first: String = _log.take_into(faults)
	if faults.errors > 0:
		_fail("%d errors, first: %s" % [faults.errors, first])
	if faults.save_failures + faults.load_failures > 0:
		_fail("%d saves and %d loads failed" % [faults.save_failures, faults.load_failures])
	if not result.failed():
		saves.delete()
	return result


func _step() -> void:
	if _controller.awaiting() == RunController.AWAIT_SET_OVER and not _resumed:
		_resumed = true
		_resume()
		return
	_resumed = false
	super()


func _send(command: String, reason: int) -> void:
	if reason != RunController.OK:
		faults.refused_commands += 1
	super(command, reason)


func _finish() -> void:
	var loop: RunLoop = _controller.run_loop()
	faults.bot_actions += _refused_before + loop.refused_bot_actions
	if _refused_before > 0:
		_fail("%d bot actions refused before the last resume" % _refused_before)
	super()


## Loads the save into a new controller, checks it matches the current run, and continues
## with it.
func _resume() -> void:
	var before: Dictionary = _controller.state_copy().to_dict()
	var awaited: int = _controller.awaiting()
	var resumed: RunController = new_controller()
	if not resumed.continue_saved(saves):
		resumed.free()
		faults.load_failures += 1
		_fail("the save at Year %d did not load" % _year())
		return
	if resumed.state_copy().to_dict() != before or resumed.awaiting() != awaited:
		faults.mismatches += 1
		_fail("the run resumed at Year %d is not the run saved" % _year())
	var loop: RunLoop = _controller.run_loop()
	_refused_before += loop.refused_bot_actions
	_controller.event_emitted.disconnect(_on_event)
	_controller.free()
	_controller = resumed
	_controller.event_emitted.connect(_on_event)
