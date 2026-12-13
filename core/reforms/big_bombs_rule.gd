class_name BigBombsRule
extends ModifierEffect
## Industrialization's rule: five or more cards of one rank are a bomb for the holder's seat
## only, and each card past the fourth adds Zeal to that play. Others answer one with the
## Rocket.

## Zeal each card past the fourth adds, in hundredths.
const ZEAL_PERCENT: String = "zeal_percent_per_card"


## Requires the Zeal each card past the fourth adds.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([ZEAL_PERCENT])


## Makes five or more cards of one rank a bomb.
func build_ruleset(context: RulesetContext) -> void:
	context.params.five_plus_is_bomb = true


## Adds Zeal for each card past the fourth in a bomb.
func play_scored(context: PlayContext) -> void:
	var pattern: Pattern = context.pattern
	if pattern.type != Pattern.Type.BOMB or pattern.card_count <= Pattern.MIN_BOMB_WIDTH:
		return
	context.add_zeal += fraction(
		(pattern.card_count - Pattern.MIN_BOMB_WIDTH) * parameters[ZEAL_PERCENT]
	)
