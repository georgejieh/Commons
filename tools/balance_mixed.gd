class_name BalanceMixed
extends BalanceStrategy
## Strategy for a player who takes what is cheap: calls but never grabs, over-claims only
## while the audit is light, buys a Directive, then shops as collective while keeping some
## coupons back, buys one black market item per visit while Resentment is low, and swaps
## in its plot.


func name() -> String:
	return "mixed"


func bid(is_grab: bool, bot_calls: bool) -> bool:
	return bot_calls and not is_grab


func need(true_need: int, _cap: int, audit_faces: int) -> int:
	if audit_faces > params.over_claim_faces:
		return true_need
	return true_need + roundi(true_need * params.over_claim_percent / 100.0)


## Buys a Directive first, using all its coupons; then at the state store, spending only
## coupons above the amount kept back; then the dearest affordable black market item, once
## a visit.
func purchase(visit: BalanceVisit) -> BalanceOffer:
	var directive: BalanceOffer = directive_purchase(visit, visit.coupons)
	if directive != null:
		return directive
	var offer: BalanceOffer = store_purchase(visit, visit.coupons - params.kept_back)
	if offer != null:
		return offer
	if visit.market_bought > 0 or visit.resentment >= params.resentment_limit:
		return null
	return BalanceOffer.dearest_of_any(visit.market, visit.coupons)


func swaps() -> bool:
	return true
