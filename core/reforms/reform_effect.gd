class_name ReformEffect
extends RefCounted
## Base for a Reform's behaviour. A Reform changes one value the run reads for the rest of
## the run (a limit, a Quota payout or cost, envelope choices, deck handling). Each effect
## overrides its own query, leaves the others at their defaults, and changes no state.

## The definition's parameters, copied in by the registry. Read only keys that
## required_parameters() names.
var parameters: Dictionary[String, int] = {}


## Returns the names of the parameters the definition must supply.
func required_parameters() -> PackedStringArray:
	return PackedStringArray()


## Returns how many more Cadres the player can hold.
func extra_cadres() -> int:
	return 0


## Returns how many more Campaigns the player can hold.
func extra_campaigns() -> int:
	return 0


## Returns how many more items every envelope offers.
func extra_envelope_choices() -> int:
	return 0


## Returns the extra coupons for every Quota met.
func quota_coupons() -> int:
	return 0


## Returns the Famine removed from every missed Quota.
func famine_relief() -> int:
	return 0


## Returns true when the deck is gathered and cut, not shuffled, between a Quota's rounds.
func gathers_deck() -> bool:
	return false


## Returns how many ranks are drawn wild with every deal, for the player's seat only.
func wild_ranks_per_round() -> int:
	return 0


## Returns the hooks of the rule this Reform gives the player's seat, or none. The run adds
## the rule to the modifier stack each round, after the Cadres.
func rule_hooks() -> Array[String]:
	return []


## Returns the rule's effect with this Reform's parameters, or null if there is no rule.
func table_rule() -> ModifierEffect:
	return null
