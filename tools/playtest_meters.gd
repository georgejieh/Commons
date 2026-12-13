extends WalkBase
## Playtest frames of the Famine and Denunciation meters moving, forced because the demo
## table starts both at 0. Changes go through TableHud.nudge_meter and play SLOW times slower
## than in the game, because a runner without a GPU draws too few frames to catch the motion.

const FAMINE: String = RunCorrections.FAMINE
const DENUNCIATION: String = RunCorrections.DENUNCIATION
## Factor by which the photographed changes are slowed.
const SLOW: float = 16.0


## Takes every frame of the meters, then restores the bars to the run's values.
func frames(table: Node) -> void:
	var hud: Object = member(table, "hud")
	for meter: String in [FAMINE, DENUNCIATION]:
		_expect(bool(hud.call("shows_meter", meter)), "METER %s NOT SHOWN" % meter)
	await _settle_at(hud, 30.0, 60.0)
	await _shot("table_meters_filled")
	var desk: DeskTop = TableDesk.DESK
	var presets: MotionPresets = UiMotion.PRESETS
	var original_times: Array[float] = [desk.fill_time, presets.score_label_time]
	desk.fill_time *= SLOW
	presets.score_label_time *= SLOW
	var rising: Range = member(hud, "denunciation")
	_nudge_to(hud, DENUNCIATION, 72.0)
	await _shot_when("table_meter_rising_0", func() -> bool: return rising.value > 60.5)
	await _shot_when("table_meter_rising_1", func() -> bool: return rising.value >= 66.0)
	await _shot_when("table_meter_rising_2", func() -> bool: return rising.value >= 71.99)
	await _settle_at(hud, 30.0, 72.0)
	var falling: Range = member(hud, "famine")
	_nudge_to(hud, FAMINE, 10.0)
	await _shot_when("table_meter_falling", func() -> bool: return falling.value <= 20.0)
	desk.fill_time = original_times[0]
	presets.score_label_time = original_times[1]
	await _settle_at(hud, 100.0, 100.0)
	await _shot("table_meters_full")
	var controller: Object = _controller()
	var figures: Object = member(controller, "figures")
	hud.call("sync", member(controller, "run"), float(figures.call("target")))
	await _frames(4)


## Moves the bars to `famine` and `denunciation` and waits until their tickets are gone.
func _settle_at(hud: Object, famine: float, denunciation: float) -> void:
	_nudge_to(hud, FAMINE, famine)
	_nudge_to(hud, DENUNCIATION, denunciation)
	var is_settled: Callable = func() -> bool:
		for meter: String in [FAMINE, DENUNCIATION]:
			var ticket: Control = hud.call("ticket", meter)
			var goal: float = hud.call("goal", meter)
			if ticket.visible or not is_equal_approx(_shown(hud, meter), goal):
				return false
		return true
	if not await _until(is_settled, WAIT_SECONDS * 2.0):
		_fail("METERS NEVER SETTLED AT %d AND %d" % [famine, denunciation])
	await _frames(4)


## Nudges the `meter` bar by the change that takes it to `value`, as a meter event does.
func _nudge_to(hud: Object, meter: String, value: float) -> void:
	var goal: float = hud.call("goal", meter)
	if not is_equal_approx(goal, value):
		hud.call("nudge_meter", meter, value - goal)


## Takes the frame `name` once `is_ready` returns true, or fails if it never does.
func _shot_when(name: String, is_ready: Callable) -> void:
	if not await _until(is_ready):
		_fail("NO FRAME %s: THE METER NEVER GOT THERE" % name.to_upper())
	await _shot(name)


func _shown(hud: Object, meter: String) -> float:
	var bar: Range = member(hud, "famine" if meter == FAMINE else "denunciation")
	return bar.value
