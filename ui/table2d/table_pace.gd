class_name TablePace
extends RefCounted
## The table's pace: the step between events, and every wait measured in it, at the pace
## chosen in settings, faster while the player sits out. It takes hold at once, mid-round.


## Sets the event queue's step and its waits from the base step.
static func apply(
	player: EventPlayer, motion: TableMotion, moments: TableMoments, sit_out: SitOut, base: float
) -> void:
	player.step = base * sit_out.pace()
	moments.sequence.hurrying_villagers = sit_out.is_active()
	player.play_wait = UiMotion.PRESETS.fly_time * player.step / UiMotion.PRESETS.event_step
	# The beat a villager's seat is marked for before its cards leave; none when still.
	player.wind = 0.0
	if not motion.still:
		player.wind = UiMotion.PRESETS.wind_up * player.step / UiMotion.PRESETS.event_step
	player.holds = {
		RunEvent.Type.NEED_DECLARED: player.step, RunEvent.Type.SHARE_PAID: player.step * 1.6
	}


## Takes a changed setting to the table's motion. True when the pace must be set again.
static func on_setting(key: String, motion: TableMotion) -> bool:
	if key == UiMotion.SETTING:
		motion.set_still(UiMotion.reduced())
	return key == UiMotion.SETTING or key == SettingsPanel.PACE_SETTING
