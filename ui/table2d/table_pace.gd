class_name TablePace
extends RefCounted
## Sets the table's pace: the step between events and every wait derived from it, using the
## pace chosen in settings and faster while the player sits out. Takes effect immediately.


## Sets the event queue's step and waits from the `base` step.
static func apply(
	player: EventPlayer, motion: TableMotion, moments: TableMoments, sit_out: SitOut, base: float
) -> void:
	player.step = base * sit_out.pace()
	moments.sequence.hurrying_villagers = sit_out.is_active()
	player.play_wait = UiMotion.PRESETS.fly_time * player.step / UiMotion.PRESETS.event_step
	# The beat a villager's seat is highlighted before its cards leave; none when held still.
	player.wind = 0.0
	if not motion.still:
		player.wind = UiMotion.PRESETS.wind_up * player.step / UiMotion.PRESETS.event_step
	player.holds = {
		RunEvent.Type.NEED_DECLARED: player.step, RunEvent.Type.SHARE_PAID: player.step * 1.6
	}


## Applies a changed setting to the table's motion. Returns true if the pace must be set
## again.
static func on_setting(key: String, motion: TableMotion) -> bool:
	if key == UiMotion.SETTING:
		motion.set_still(UiMotion.reduced())
	return key == UiMotion.SETTING or key == SettingsPanel.PACE_SETTING
