class_name RehabilitationEffect
extends ModifierEffect
## Raises the holder's cards of the picked rank past other ranks, more the longer it is held:
## `first_steps` in the Year it is bought, `steps_per_year` more each Year after. A step moves
## the rank just above the next rank up; it never passes the jokers. Hand types still use
## printed ranks. If no rank was picked (reeducation hands it over), it uses the data's rank.

## Parameter key: rank that climbs, used when none was picked at purchase.
const RANK: String = "rank"
## Parameter key: steps climbed in the Year it is bought.
const FIRST_STEPS: String = "first_steps"
## Parameter key: steps climbed for each Year after.
const STEPS_PER_YEAR: String = "steps_per_year"


## Requires the rank, the first Year's steps and the steps per Year.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([RANK, FIRST_STEPS, STEPS_PER_YEAR])


## Lists the parameter that must be a valid rank.
func rank_parameters() -> PackedStringArray:
	return PackedStringArray([RANK])


## Moves the rank up past the next ranks, one step at a time, stopping below the jokers.
func build_rank_map(context: RankMapContext) -> void:
	var rank: int = picked()
	for _step: int in steps():
		var up: int = RankShift.next_up(context.rank_map, rank)
		if up == Ranks.INVALID or RankShift.is_joker(up):
			return
		RankShift.move_above(context.rank_map, rank, up, context.step)


## Returns the rank picked at purchase, or the data's rank when none was picked.
func picked() -> int:
	return memo.value(CadreMemo.RANK, parameters[RANK])


## Returns the steps due this Year, before the jokers cap them.
func steps() -> int:
	return parameters[FIRST_STEPS] + parameters[STEPS_PER_YEAR] * memo.value(CadreMemo.YEARS)


## Returns the steps the rank can take in printed order before reaching the jokers.
func steps_taken() -> int:
	return mini(steps(), maxi(Ranks.TWO - picked(), 0))


## Returns the rank and its steps taken, for the Cadre's state line.
func state_values() -> Dictionary[String, Variant]:
	return {"rank": picked(), "steps": steps_taken()}
