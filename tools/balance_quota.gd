class_name BalanceQuota
extends RefCounted
## One Quota a harness run played to its end: its place in the run, the progress banked
## against its target, the coupons held after it, and how many seated villager households
## met and missed their own Quota. One row of reports/balance_quotas.csv.

const HEADER: String = (
	"seed,strategy,quota,year,kind,target,progress,met,rounds,coupons_before_shop,"
	+ "coupons_after_shop,cadres,hand_levels,famine,denunciation,resentment,"
	+ "households_met,households_missed"
)
## Names of RunState.SetType, in enum order.
const KINDS: Array[String] = ["small", "large", "boss"]

## Position of the Quota in the run, counting from 1.
var index: int = 0
var year: int = 0
var kind: String = ""
var target: float = 0.0
## Progress banked at the Quota's end.
var progress: float = 0.0
var met: bool = false
var rounds: int = 0
## Coupons when the Quota ended (pay included) and when the player left the shops; equal
## if no shop followed.
var coupons_before_shop: int = 0
var coupons_after_shop: int = 0
var cadres: int = 0
## Sum of every hand type's level.
var hand_levels: int = 0
var famine: int = 0
var denunciation: int = 0
var resentment: int = 0
## Seated villager households that met, and that missed, their own Quota at the close.
var households_met: int = 0
var households_missed: int = 0


## Returns the row for the Quota that `state` has just ended, against `quota_target`.
static func of(state: RunState, quota_target: float) -> BalanceQuota:
	var row: BalanceQuota = BalanceQuota.new()
	row.index = state.set_number() + 1
	row.year = state.year
	row.kind = KINDS[state.set_type]
	row.target = quota_target
	row.progress = state.set_progress
	row.met = state.set_progress >= quota_target
	row.rounds = state.round_index
	row.coupons_before_shop = state.coupons
	row.coupons_after_shop = state.coupons
	row.cadres = state.inventory.cadres.size()
	for level: int in state.hand_levels.to_array():
		row.hand_levels += level
	row.famine = state.famine
	row.denunciation = state.denunciation
	row.resentment = state.resentment
	return row


## Returns true if a household's VILLAGER_HUNGER event at a close means it met its own
## Quota: its hunger fell, or stayed at zero where it could not fall. Any rise, or no
## change above zero, is a miss.
static func met_own(event: RunEvent) -> bool:
	return event.value < 0 or (event.value == 0 and event.amount <= 0.0)


## Returns progress as a share of the target.
func share() -> float:
	return progress / target if target > 0.0 else 0.0


## Returns the progress made per round in this Quota.
func per_round() -> float:
	return progress / rounds if rounds > 0 else 0.0


## Returns this Quota as one row of reports/balance_quotas.csv.
func csv(seed_value: int, strategy: String) -> String:
	var cells: Array[String] = [
		str(seed_value),
		strategy,
		str(index),
		str(year),
		kind,
		"%.1f" % target,
		"%.1f" % progress,
		"1" if met else "0",
		str(rounds),
		str(coupons_before_shop),
		str(coupons_after_shop),
		str(cadres),
		str(hand_levels),
		str(famine),
		str(denunciation),
		str(resentment),
		str(households_met),
		str(households_missed),
	]
	return ",".join(cells)
