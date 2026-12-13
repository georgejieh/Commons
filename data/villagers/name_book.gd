class_name NameBook
extends Resource
## Every name the game draws or refuses: era pools of given names by generation, given names
## blocked with every surname, full names blocked as a pair ("Surname Given"), the surnames the
## first launch offers, and the surname a run uses when the profile has none.

## The era pools of given names, in generation order.
@export var pools: Array[NamePool] = []
## Given names that are never drawn, with any surname.
@export var blocked_given: Array[String] = []
## Full names, written "Surname Given", that are never drawn.
@export var blocked_pairs: Array[String] = []
## The surnames the first launch offers.
@export var offered_surnames: Array[String] = []
## Surname for a profile with none, which only tests and the demo can have.
@export var fallback_surname: String = "Zhang"


## Returns the index of the pool a generation draws from: the last one whose first generation it
## has reached, or the first pool for generation 0 (a run outside the profile).
func pool_index(generation: int) -> int:
	var found: int = 0
	for index: int in pools.size():
		if pools[index].first_generation <= maxi(generation, 1):
			found = index
	return found


## Returns true when the given name may never be drawn with this surname.
func blocked(surname: String, given: String) -> bool:
	if blocked_given.has(given):
		return true
	return blocked_pairs.has("%s %s" % [surname, given])
