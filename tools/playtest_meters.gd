extends WalkBase
## The rack's two meters seen to move (fix 22), forced for frames since the demo's table
## stands both at 0: Famine and Denunciation filled and settled, Denunciation rising by 12
## at three points of its fill with its ticket, Famine falling by 20 with its ticket, and
## both at their fullest. Each change goes through TableHud.nudge_meter, the call a
## METER_CHANGED event makes, so it moves the view alone and never the run; the bars are
## set back as the run has them after, through the table's own sync. The two changes are
## played SLOW times as long as the game plays them, the fill and the ticket alike, since
## a runner with no graphics card draws too few frames a second to catch 0.6 s of motion:
## render 27's frames all stood at the end with the ticket gone.
## Development only; tools/ never ships.

const FAMINE: String = RunCorrections.FAMINE
const DENUNCIATION: String = RunCorrections.DENUNCIATION
## How many times as long the photographed changes take.
const SLOW: float = 16.0


## Every frame of the meters, then the bars put back as the run has them.
func frames(table: Node) -> void:
	var hud: Object = member(table, "hud")
	for meter: String in [FAMINE, DENUNCIATION]:
		_expect(bool(hud.call("shows_meter", meter)), "METER %s NOT SHOWN" % meter)
	await _settle_at(hud, 30.0, 60.0)
	await _shot("table_meters_filled")
	var desk: DeskTop = TableDesk.DESK
	var presets: MotionPresets = UiMotion.PRESETS
	var paces: Array[float] = [desk.fill_time, presets.score_label_time]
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
	desk.fill_time = paces[0]
	presets.score_label_time = paces[1]
	await _settle_at(hud, 100.0, 100.0)
	await _shot("table_meters_full")
	var controller: Object = _controller()
	var figures: Object = member(controller, "figures")
	hud.call("sync", member(controller, "run"), float(figures.call("target")))
	await _frames(4)


## Moves both bars to famine and denunciation and waits until their tickets are gone.
func _settle_at(hud: Object, famine: float, denunciation: float) -> void:
	_nudge_to(hud, FAMINE, famine)
	_nudge_to(hud, DENUNCIATION, denunciation)
	var quiet: Callable = func() -> bool:
		for meter: String in [FAMINE, DENUNCIATION]:
			var ticket: Control = hud.call("ticket", meter)
			var goal: float = hud.call("goal", meter)
			if ticket.visible or not is_equal_approx(_shown(hud, meter), goal):
				return false
		return true
	if not await _until(quiet, WAIT_SECONDS * 2.0):
		_fail("METERS NEVER SETTLED AT %d AND %d" % [famine, denunciation])
	await _frames(4)


## Sends meter the change that takes its bar to value, as the run's meter event does.
func _nudge_to(hud: Object, meter: String, value: float) -> void:
	var goal: float = hud.call("goal", meter)
	if not is_equal_approx(goal, value):
		hud.call("nudge_meter", meter, value - goal)


## Photographs name once ready holds, or says it never did.
func _shot_when(name: String, ready: Callable) -> void:
	if not await _until(ready):
		_fail("NO FRAME %s: THE METER NEVER GOT THERE" % name.to_upper())
	await _shot(name)


func _shown(hud: Object, meter: String) -> float:
	var bar: Range = member(hud, "famine" if meter == FAMINE else "denunciation")
	return bar.value
