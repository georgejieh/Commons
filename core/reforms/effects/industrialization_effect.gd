class_name IndustrializationEffect
extends ReformEffect
## Industrialization: the player's bombs may hold five or more cards, and each card past
## the fourth adds Zeal. Its rule is BigBombsRule, applied to the player's seat each round.


## Requires what its rule requires: the Zeal per card past the fourth.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([BigBombsRule.ZEAL_PERCENT])


## Returns the hooks of BigBombsRule: it builds the ruleset and scores plays.
func rule_hooks() -> Array[String]:
	return [Hooks.BUILD_RULESET, Hooks.PLAY_SCORED]


## Returns a new BigBombsRule with this Reform's parameters.
func table_rule() -> ModifierEffect:
	var rule: BigBombsRule = BigBombsRule.new()
	rule.parameters = parameters.duplicate()
	return rule
