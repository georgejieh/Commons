class_name RunFigures
extends RefCounted
## The run's numbers for screens to show: Quota reward and target, the norm, slots, risk
## costs, the audit chance and hand levels. Built by RunController as controller.figures.

var _loop: RunLoop


func _init(loop: RunLoop) -> void:
	_loop = loop


## Returns the current Set's target, as RunLoop.target() computes it.
func target() -> float:
	return _loop.target()


## Returns the maximum number of rounds in a Set of this run.
func max_rounds() -> int:
	return _loop.sets().max_rounds()


## Returns the coupons the current Set pays when its Quota is met, including a Reform's extra.
func quota_reward() -> int:
	return _loop.sets().reward(_loop.state.set_type) + RunReforms.quota_coupons(_loop.state)


## Returns the overfulfilment steps the Set just finished earned; 0 while a Set is in play.
func over_steps() -> int:
	return _loop.state.over_steps


## Returns the extra coupons those steps paid, on top of quota_reward().
func over_bonus() -> int:
	return _loop.sets().over_bonus(_loop.state.over_steps)


## Returns how far the norm has raised targets, in percent of each base target. After a Set
## ends it already includes that Set's steps, which raise later Quotas.
func norm_percent() -> int:
	return _loop.sets().norm_percent(_loop.state.norm_steps)


## Returns how far one norm step raises targets, in percent.
func norm_step_percent() -> int:
	return _loop.sets().norm_percent(1)


## Returns how far the Set just finished raised the norm, in percent.
func norm_added_percent() -> int:
	return _loop.sets().norm_percent(_loop.state.over_steps)


## True while high Famine cuts the store's slots.
func is_rationed() -> bool:
	return _loop.state.rationed


## Returns the Famine value rationing must fall below to lift.
func rationing_lifts_below() -> int:
	var bands: MeterBands = RunDefaults.METERS.famine
	return bands.mid - bands.rearm_margin


## Returns the number of Cadres the player can hold, Reforms included.
func cadre_slots() -> int:
	return RunReforms.cadre_slots(_loop.state)


## Returns the number of Campaigns the player can hold, Reforms included.
func campaign_slots() -> int:
	return RunReforms.campaign_slots(_loop.state)


## Returns the need every villager declares by default, a fair starting point for the
## player's choice.
func base_need() -> int:
	return RunDefaults.PARAMS.base_need


## Returns the Resentment added when the player grabs a held landlord seat.
func grab_cost() -> int:
	return RunDefaults.RESENTMENT.grab


## Returns the Resentment added by every black market purchase.
func purchase_resentment() -> int:
	return RunDefaults.RESENTMENT.private_purchase


## Returns the Denunciation added when an audit catches a lie about need.
func lie_cost() -> int:
	return RunDefaults.METERS.source(RunMeters.CAUGHT_LIE).amount


## Returns the chance, 0 to 1, that each claim on the Commons is audited this round.
func audit_chance() -> float:
	return _loop.audit_chance()


## Returns the level of hand type `type` in this run.
func hand_level(type: int) -> int:
	return _loop.state.hand_levels.level_of(type as Pattern.Type)


## Returns the Rate of hand type `type` at `level`, from the scorer's table.
func hand_rate(type: int, level: int) -> int:
	return Scorer.DEFAULT_PARAMS.rate_for(type, level)


## Returns the highest level a hand type reaches.
func max_hand_level() -> int:
	return Scorer.DEFAULT_PARAMS.max_level
