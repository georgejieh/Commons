class_name BalanceResult
extends RefCounted
## Result of one harness run: its CSV row, and the counts that show each strategy made its
## own choices.

const HEADER: String = (
	"seed,strategy,stake,outcome,survived,year,quota,class,quotas_met,quotas_played,"
	+ "coupons,famine,denunciation,resentment,starved,households_met,households_missed,"
	+ "hungry_quotas,starving_quotas,cadres,campaigns_used,deck_spent,marks_spent,seconds,"
	+ "failure"
)

var seed_value: int = 0
var strategy: String = ""
var stake: int = 0
var outcome: String = ""
var survived: bool = false
var year: int = 0
## The Quota reached, counting from 1 across the run.
var quota: int = 0
var landlord_class: bool = false
var quotas_met: int = 0
var quotas_played: int = 0
var coupons: int = 0
var famine: int = 0
var denunciation: int = 0
var resentment: int = 0
var starved: int = 0
## Over the run's closed Quotas: seated villager households that met and missed their own
## Quota, and households a close left hungry or starving (once per Quota). From the ledger.
var households_met: int = 0
var households_missed: int = 0
var hungry_quotas: int = 0
var starving_quotas: int = 0
var cadres: int = 0
var campaigns_used: int = 0
## Coupons spent over the run on deck stall cards and on both desks' marks, per the ledger.
var deck_spent: int = 0
var marks_spent: int = 0
var seconds: float = 0.0
## Why the run failed: a refused command or bot action, a script error or the command
## limit. Empty if the run played to its end.
var failure: String = ""
## The run Quota by Quota, with where its coupons came from and went.
var ledger: BalanceLedger = BalanceLedger.new()

## The counts from here to `swapped_cards` record each strategy's choices; tests read them.
var calls: int = 0
var grabs: int = 0
var landlord_rounds: int = 0
var max_need: int = 0
## State store purchases besides Directives, and Directives issued.
var store_buys: int = 0
var directive_buys: int = 0
var market_buys: int = 0
## Resentment from black market purchases and private Cadres.
var market_resentment: int = 0
## Fewest coupons left by a state store purchase other than a Directive; -1 before any.
var store_floor: int = -1
## Black market purchases made while Resentment was at or over the mixed player's limit.
var market_buys_over_limit: int = 0
## Most black market purchases in one visit.
var market_buys_per_visit: int = 0
var swapped_cards: int = 0
## Wild-rank items bought by ID, and ranks made wild over the run. For the harness's closing
## line; not in the CSV.
var wild_buys: Dictionary[String, int] = {}
var wild_draws: int = 0
var workers_used: int = 0
var rerolls: int = 0
## Second-wave items bought at either counter, and second-wave Campaigns used, by ID. For
## the harness's closing line; not in the CSV.
var wave_buys: Dictionary[String, int] = {}
var wave_uses: Dictionary[String, int] = {}


## Fills the final numbers from the run's last `state` and its ledger.
func finish(state: RunState) -> void:
	outcome = Endings.outcome(state, RunDefaults.METERS)
	survived = not Endings.is_death(outcome)
	year = state.year
	quota = state.set_number() + 1
	landlord_class = YearClass.is_landlord(state)
	coupons = state.coupons
	famine = state.famine
	denunciation = state.denunciation
	resentment = state.resentment
	cadres = state.inventory.cadres.size()
	deck_spent = ledger.spent["deck_cards"]
	marks_spent = ledger.spent["marks"]
	hungry_quotas = ledger.hungry_quotas
	starving_quotas = ledger.starving_quotas
	for row: BalanceQuota in ledger.quotas:
		households_met += row.households_met
		households_missed += row.households_missed


## Returns true if the run failed.
func failed() -> bool:
	return not failure.is_empty()


## Returns the run's CSV row. Wall seconds are included only if `with_seconds`, since they
## are the only column that differs between two plays of a seed.
func csv(with_seconds: bool = true) -> String:
	var cells: Array[String] = [
		str(seed_value),
		strategy,
		str(stake),
		outcome,
		"1" if survived else "0",
		str(year),
		str(quota),
		"landlord" if landlord_class else "peasant",
		str(quotas_met),
		str(quotas_played),
		str(coupons),
		str(famine),
		str(denunciation),
		str(resentment),
		str(starved),
		str(households_met),
		str(households_missed),
		str(hungry_quotas),
		str(starving_quotas),
		str(cadres),
		str(campaigns_used),
		str(deck_spent),
		str(marks_spent),
		"%.2f" % seconds if with_seconds else "",
		failure.replace(",", ";"),
	]
	return ",".join(cells)
