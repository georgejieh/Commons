class_name RunStakes
extends RefCounted
## Applies a stake's number changes to the run, always on copies and never on shared
## Resources. A stake includes every lower stake's changes, so its numbers are their sum.

## The stakes in order, each holding only the numbers it changes itself.
const STAKES: StakeList = preload("res://data/run/stakes/stakes.tres")
## Divisor that turns a whole-number percent into a fraction.
const PERCENT: int = 100


## Returns the highest stake index.
static func last(list: StakeList = STAKES) -> int:
	return list.stakes.size() - 1


## Returns a new StakeDef summing the stake's numbers with every lower stake's. A stake past
## the last counts as the last.
static func total(stake: int, list: StakeList = STAKES) -> StakeDef:
	var stake_sum: StakeDef = StakeDef.new()
	for index: int in mini(stake, last(list)) + 1:
		var level: StakeDef = list.stakes[index]
		stake_sum.target_percent += level.target_percent
		stake_sum.store_slot_cut += level.store_slot_cut
		stake_sum.famine += level.famine
		stake_sum.denunciation += level.denunciation
		stake_sum.audit_faces += level.audit_faces
		stake_sum.ladder_severity += level.ladder_severity
	return stake_sum


## Returns a copy of `params` with `cut` slots removed and only `envelopes` offered.
static func shop(params: ShopParams, cut: int, envelopes: Array[EnvelopeDef]) -> ShopParams:
	var copy: ShopParams = params.duplicate()
	copy.slots = maxi(params.slots - cut, 0)
	copy.envelopes = envelopes
	return copy


## Returns a copy of `params` with the stake's extra base faces; NeedAudit still caps them.
static func audit(params: AuditParams, stake_sum: StakeDef) -> AuditParams:
	var copy: AuditParams = params.duplicate()
	copy.base_faces = params.base_faces + stake_sum.audit_faces
	return copy


## Returns a copy of `params` with every Set type's severity budget raised by the stake.
static func ladder(params: LadderParams, stake_sum: StakeDef) -> LadderParams:
	var copy: LadderParams = params.duplicate()
	var budgets: Array[int] = []
	for budget: int in params.severity_budgets:
		budgets.append(budget + stake_sum.ladder_severity)
	copy.severity_budgets = budgets
	return copy


## Returns a copy of `params` with every target raised by the stake's percent.
static func sets(params: SetParams, stake_sum: StakeDef) -> SetParams:
	var copy: SetParams = params.duplicate()
	var targets: Array[float] = []
	for target: float in params.targets:
		targets.append(target * (PERCENT + stake_sum.target_percent) / PERCENT)
	copy.targets = targets
	return copy
