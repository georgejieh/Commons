class_name BalanceStrategy
extends RefCounted
## Base class of the three harness players (collective, private, mixed). A strategy makes
## every choice in a run except card play, which the Hard bot makes for all three. It
## answers from plain values, so a test can query it without a run; subclasses override
## the choices where they differ.

var params: BalanceParams


func _init(numbers: BalanceParams) -> void:
	params = numbers


## Returns the name used in reports and on the command line.
func name() -> String:
	return ""


## Returns whether to claim the landlord seat. `is_grab` is true if another seat holds it;
## `bot_calls` is the Hard bot's call decision for this hand.
func bid(_is_grab: bool, _bot_calls: bool) -> bool:
	return false


## Returns the need to claim on the Commons, given the true need, the panel's maximum and
## the number of audit die faces that trigger an audit.
func need(true_need: int, _cap: int, _audit_faces: int) -> int:
	return true_need


## Returns the next purchase this visit, or null when the strategy is done buying.
func purchase(_visit: BalanceVisit) -> BalanceOffer:
	return null


## Returns true if the strategy rerolls the black market now.
func rerolls(_visit: BalanceVisit) -> bool:
	return false


## Returns true if the strategy uses this Campaign as soon as its rules allow.
func uses_campaign(campaign_id: String) -> bool:
	return not params.shunned_campaigns.has(campaign_id)


## Returns true if the strategy swaps hand cards for plot cards.
func swaps() -> bool:
	return false


## Returns the Directive every strategy buys first: the cheapest within `budget`, once per
## visit, or null.
static func directive_purchase(visit: BalanceVisit, budget: int) -> BalanceOffer:
	if visit.directive_bought:
		return null
	return BalanceOffer.cheapest(visit.store, BalanceOffer.Kind.DIRECTIVE, budget)


## Returns the collective player's state store purchase within `budget` coupons, in order:
## Directive, dearest Cadre, Reform, envelope, Campaign, deck card, desk mark.
static func store_purchase(visit: BalanceVisit, budget: int) -> BalanceOffer:
	var directive: BalanceOffer = directive_purchase(visit, budget)
	if directive != null:
		return directive
	for kind: BalanceOffer.Kind in [
		BalanceOffer.Kind.CADRE,
		BalanceOffer.Kind.REFORM,
		BalanceOffer.Kind.ENVELOPE,
		BalanceOffer.Kind.CAMPAIGN,
		BalanceOffer.Kind.DECK_CARD,
		BalanceOffer.Kind.MARK,
	]:
		var offer: BalanceOffer = BalanceOffer.dearest(visit.store, kind, budget)
		if offer != null:
			return offer
	return null


## Returns the swap private and mixed make: lowest hand cards for highest plot cards, one
## for one, up to `limit`, while the plot card ranks higher. Returns [hand IDs, plot IDs].
static func best_swap(
	hand: Array[CardInstance], plot: Array[CardInstance], limit: int, rank_map: PackedByteArray
) -> Array[Array]:
	var low: Array[CardInstance] = BalanceCards.sorted(hand, rank_map, true)
	var high: Array[CardInstance] = BalanceCards.sorted(plot, rank_map, false)
	var hand_ids: Array[int] = []
	var plot_ids: Array[int] = []
	for index: int in mini(limit, mini(low.size(), high.size())):
		if (
			BalanceCards.strength(high[index], rank_map)
			<= BalanceCards.strength(low[index], rank_map)
		):
			break
		hand_ids.append(low[index].id())
		plot_ids.append(high[index].id())
	return [hand_ids, plot_ids]
