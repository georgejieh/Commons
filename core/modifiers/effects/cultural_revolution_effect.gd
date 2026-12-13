class_name CulturalRevolutionEffect
extends ModifierEffect
## Cultural Revolution: after any bomb, the holder's rank order is reversed until the trick
## ends. Applies to the holder's seat only.


## Reverses the holder's rank order while the trick has a bomb.
func build_rank_map(context: RankMapContext) -> void:
	if context.trick_bombed:
		ReversedRanks.reverse(context.rank_map, context.step)
