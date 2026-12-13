class_name BossPool
extends Resource
## The bosses of the boss Sets: authored officials with rule twists, the twist of a risen
## villager, and the final New Landlord.

## The officials who run the boss Sets, each with a rule twist.
@export var officials: Array[ModifierDef] = []
## The twist for a villager who held the landlord seat for a whole Set; they are seated and are
## landlord from the first round.
@export var risen: ModifierDef
## The final boss, the New Landlord, who copies the player's play.
@export var new_landlord: ModifierDef
## Number of recent Sets of the player's play the New Landlord copies.
@export var style_sets: int = 3
## Win-rate points a copy of the player adds to a ranked play of the type the player played
## most; other types get a share of it in proportion to how often the player played them.
@export var style_liking: float = 0.3
## Ambition at a bid rate of 1; a rate of 0 gives the negative, one half gives none.
@export var ambition_span: float = 4.0


## Returns every boss: the officials, then the risen villager, then the New Landlord.
func all() -> Array[ModifierDef]:
	var found: Array[ModifierDef] = officials.duplicate()
	found.append(risen)
	found.append(new_landlord)
	return found
