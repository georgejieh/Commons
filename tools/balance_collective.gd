class_name BalanceCollective
extends BalanceStrategy
## Strategy for a player who trusts the village: never takes the seat, claims the true
## need, buys only at the state store (Directives first, deck goods last) and never
## enters the black market.


func name() -> String:
	return "collective"


func purchase(visit: BalanceVisit) -> BalanceOffer:
	return store_purchase(visit, visit.coupons)
