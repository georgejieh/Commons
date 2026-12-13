class_name PlannedAllocationEffect
extends ModifierEffect
## Planned Allocation: a chosen rank is dealt to the holder more often than chance, using
## the deal hook's bounded swaps. The player picks the rank when buying it; the data's rank
## is used if none was picked.

## Parameter key: rank dealt more often, used when none was picked at purchase.
const RANK: String = "rank"
## Parameter key: percent bias; 200 makes each copy twice as likely to reach the holder.
const PERCENT: String = "percent"


## Returns the parameters the effect needs: the rank and the percent.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([RANK, PERCENT])


## Returns the parameters that must be valid ranks: the rank.
func rank_parameters() -> PackedStringArray:
	return PackedStringArray([RANK])


## Swaps cards after the deal so copies of the rank reach the holder more often.
func on_deal(context: DealContext) -> void:
	var bias: DealBias = DealBias.new(holder_seat, picked(), fraction(parameters[PERCENT]))
	Dealer.rebias(context.deal, bias, context.stream)


## Returns the rank the player picked at purchase, or the data's rank if none was picked.
func picked() -> int:
	return memo.value(CadreMemo.RANK, parameters[RANK])


## Returns the rank for the Cadre's state line.
func state_values() -> Dictionary[String, Variant]:
	return {"rank": picked()}
