class_name Decomposition
extends RefCounted
## The best split of a hand into plays, with its count of leftover low singles.

## The plays the hand is split into.
var groups: Array[Pattern]
## Number of singles below a ten (in the seat's rank order) left as separate plays.
var low_singles: int


func _init(best_groups: Array[Pattern], singles_left_low: int) -> void:
	groups = best_groups
	low_singles = singles_left_low


## Returns how many plays the split takes to empty the hand.
func hands() -> int:
	return groups.size()
