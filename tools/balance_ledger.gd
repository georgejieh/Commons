class_name BalanceLedger
extends RefCounted
## A harness run Quota by Quota: one row per Quota played to its end, and where its coupons
## came from and went. Coupons a Set paid beyond its reward and overfulfilment bonus count
## as Cadre and Campaign income (Grain Loan), as does any coupon gain at the shops.

const EARNED: Array[String] = ["rewards", "overfulfilment", "cadres_and_campaigns"]
const SPENT: Array[String] = [
	"directives",
	"cadres",
	"reforms",
	"envelopes",
	"campaigns",
	"deck_cards",
	"marks",
	"market",
	"rerolls",
]
const OTHER: String = "cadres_and_campaigns"
## Spending category of a purchase by kind, for purchases outside the black market.
const USES: Dictionary[BalanceOffer.Kind, String] = {
	BalanceOffer.Kind.DIRECTIVE: "directives",
	BalanceOffer.Kind.CADRE: "cadres",
	BalanceOffer.Kind.REFORM: "reforms",
	BalanceOffer.Kind.ENVELOPE: "envelopes",
	BalanceOffer.Kind.CAMPAIGN: "campaigns",
	BalanceOffer.Kind.DECK_CARD: "deck_cards",
	BalanceOffer.Kind.MARK: "marks",
}

var quotas: Array[BalanceQuota] = []
var earned: Dictionary[String, int] = {}
var spent: Dictionary[String, int] = {}
## The run's SET_STARTED and SET_ENDED events, in order.
var events: Array[RunEvent] = []
## Households left hungry or starving at a Quota's close, summed over the run.
var hungry_quotas: int = 0
var starving_quotas: int = 0

## Coupons when the current Set started.
var _set_start: int = 0
## Households that met, and that missed, their own Quota at the current close.
var _met: int = 0
var _missed: int = 0


func _init() -> void:
	for source: String in EARNED:
		earned[source] = 0
	for use: String in SPENT:
		spent[use] = 0


## Returns the spending category of `offer`. A desk mark is "marks" at either counter;
## every other black market purchase is "market".
static func category(offer: BalanceOffer) -> String:
	if offer.market and offer.kind != BalanceOffer.Kind.MARK:
		return "market"
	return USES[offer.kind]


## Records a Set's start and end events and the households' hunger changes at its close.
## Called as each event is emitted, so `controller` still holds the state at that point.
func heard(event: RunEvent, controller: RunController) -> void:
	if event.type == RunEvent.Type.SET_STARTED:
		events.append(event)
		_set_start = controller.state_copy().coupons
		_met = 0
		_missed = 0
	elif event.type == RunEvent.Type.VILLAGER_HUNGER:
		_count_household(event)
	elif event.type == RunEvent.Type.SET_ENDED:
		events.append(event)
		var state: RunState = controller.state_copy()
		var row: BalanceQuota = BalanceQuota.of(state, controller.figures.target())
		row.households_met = _met
		row.households_missed = _missed
		quotas.append(row)
		var reward: int = controller.figures.quota_reward() if event.value == 1 else 0
		var bonus: int = controller.figures.over_bonus()
		earned["rewards"] += reward
		earned["overfulfilment"] += bonus
		earned[OTHER] += state.coupons - _set_start - reward - bonus


## Counts a household's close: whether it met its own Quota and which hunger band it ended in.
func _count_household(event: RunEvent) -> void:
	if BalanceQuota.met_own(event):
		_met += 1
	else:
		_missed += 1
	match VillagerStates.hunger_at(roundi(event.amount), RunDefaults.METERS):
		VillagerStates.Hunger.HUNGRY:
			hungry_quotas += 1
		VillagerStates.Hunger.STARVING:
			starving_quotas += 1


## Records one step at the shops: its spending category and the coupons before and after.
func shop_step(category_key: String, before: int, after: int) -> void:
	if after > before:
		earned[OTHER] += after - before
	else:
		spent[category_key] += before - after


## Records the coupons the player leaves the shops with.
func left_store(coupons: int) -> void:
	if not quotas.is_empty():
		quotas[-1].coupons_after_shop = coupons


## Returns every Quota row of the run as CSV lines.
func csv(seed_value: int, strategy: String) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	for row: BalanceQuota in quotas:
		lines.append(row.csv(seed_value, strategy))
	return lines
