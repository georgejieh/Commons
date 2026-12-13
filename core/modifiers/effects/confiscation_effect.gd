class_name ConfiscationEffect
extends ModifierEffect
## Confiscation: at each round's start, randomly chosen held Cadres are left out of the
## stack for the round; their run state is kept. Does nothing with no Cadres held.

## Parameter key: number of held Cadres left out each round.
const CADRES: String = "cadres"


## Returns the parameters the effect needs: how many Cadres to leave out.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([CADRES])


## Returns the Cadre slots left out this round, lowest first, drawn from `held` Cadres on
## `stream`. Draws nothing when none are held.
func choose(held: int, stream: RandomStream) -> Array[int]:
	var slots: Array[int] = []
	for slot: int in held:
		slots.append(slot)
	var chosen: Array[int] = []
	while chosen.size() < parameters[CADRES] and not slots.is_empty():
		chosen.append(slots.pop_at(stream.next_int(0, slots.size() - 1)))
	chosen.sort()
	return chosen
