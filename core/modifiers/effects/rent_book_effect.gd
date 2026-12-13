class_name RentBookEffect
extends ModifierEffect
## Each round the holder wins as landlord adds flat Zeal to the holder's later plays as
## landlord, and adds Resentment when the holder is the player. A win is counted on the
## turn that empties the landlord's hand.

## Parameter key: Zeal each landlord win adds, in hundredths.
const ZEAL_PERCENT: String = "zeal_percent"
## Parameter key: Resentment each win adds when the holder is the player.
const RESENTMENT: String = "resentment"
## Memo key: rounds the holder has won as landlord.
const WINS: String = "wins"


## Requires the Zeal per win and the Resentment.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([ZEAL_PERCENT, RESENTMENT])


## Adds the Zeal earned so far to the holder's plays as landlord.
func play_scored(context: PlayContext) -> void:
	if context.is_landlord:
		context.add_zeal += fraction(_zeal_percent())


## Counts a win when the holder, as landlord, goes out, and adds Resentment for the player.
func turn_taken(context: TurnContext) -> void:
	if context.seat != holder_seat or context.seat != context.landlord:
		return
	if context.is_pass() or context.cards_left != 0:
		return
	memo.add(WINS, 1)
	memo.fire()
	if context.seat == context.player:
		context.resentment += parameters[RESENTMENT]


## Returns the Zeal and wins so far, with the Zeal as the badge.
func state_values() -> Dictionary[String, Variant]:
	var zeal: float = fraction(_zeal_percent())
	return {"zeal": zeal, "wins": memo.value(WINS), "count": zeal}


func _zeal_percent() -> int:
	return parameters[ZEAL_PERCENT] * memo.value(WINS)
