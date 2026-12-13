class_name StakhanoviteEffect
extends ModifierEffect
## Adds Zeal to the holder's Straights for each card beyond a base length. Each Straight of
## `growth_length` or more cards the holder plays raises the Zeal per card for later plays.

## Parameter key: flat Zeal per card beyond the base length, in hundredths.
const ZEAL_PERCENT_PER_CARD: String = "zeal_percent_per_card"
## Parameter key: Straight length beyond which cards add Zeal.
const BASE_LENGTH: String = "base_length"
## Parameter key: amount each long Straight adds to the Zeal per card, in hundredths.
const ZEAL_PERCENT_GROWTH: String = "zeal_percent_growth"
## Parameter key: Straight length that counts as long.
const GROWTH_LENGTH: String = "growth_length"
## Memo key: long Straights the holder has played.
const LONG_STRAIGHTS: String = "long_straights"


## Requires the Zeal per card, the base length, the growth and the long length.
func required_parameters() -> PackedStringArray:
	return PackedStringArray(
		[ZEAL_PERCENT_PER_CARD, BASE_LENGTH, ZEAL_PERCENT_GROWTH, GROWTH_LENGTH]
	)


## Adds Zeal for each card of a Straight beyond the base length.
func play_scored(context: PlayContext) -> void:
	if context.pattern.type != Pattern.Type.STRAIGHT:
		return
	var extra_cards: int = maxi(0, context.pattern.card_count - parameters[BASE_LENGTH])
	context.add_zeal += fraction(extra_cards * _per_card())


## Counts a long Straight played by the holder, which raises the Zeal per card.
func turn_taken(context: TurnContext) -> void:
	if context.seat != holder_seat or context.is_pass():
		return
	var pattern: Pattern = context.pattern
	if pattern.type == Pattern.Type.STRAIGHT and pattern.card_count >= parameters[GROWTH_LENGTH]:
		memo.add(LONG_STRAIGHTS, 1)
		memo.fire()


## Returns the current Zeal per card, which is also the badge.
func state_values() -> Dictionary[String, Variant]:
	var zeal: float = fraction(_per_card())
	return {"zeal": zeal, "count": zeal}


# Zeal per card in hundredths: the data's value plus the growth from long Straights.
func _per_card() -> int:
	return (
		parameters[ZEAL_PERCENT_PER_CARD]
		+ parameters[ZEAL_PERCENT_GROWTH] * memo.value(LONG_STRAIGHTS)
	)
