class_name ActiveModifier
extends RefCounted
## A modifier in play. Slot and ladder order follow the order entries were added.

## Number of run-order groups: Cadres, then debuffs, then the boss rule.
const ORDER_GROUPS: int = 3
## Order group of Cadres and anything that is not a debuff or boss rule; runs first.
const GROUP_CADRE: int = 0
## Order group of debuffs; runs after Cadres.
const GROUP_DEBUFF: int = 1
## Order group of boss twists; runs last.
const GROUP_BOSS: int = 2

## The definition this entry runs.
var definition: ModifierDef
## The effect script for the definition; its holder_seat is the seat that holds it.
var effect: ModifierEffect
## False once disabled, for example by Appeal; a disabled entry runs no hooks.
var enabled: bool = true
## Which seats its rule and rank hooks build for; set once from how the modifier is held.
var rules_reach: SeatScope.Reach
## Which seats' plays its scoring hooks score; set once from how the modifier is held.
var score_reach: SeatScope.Reach


func _init(modifier: ModifierDef, modifier_effect: ModifierEffect) -> void:
	definition = modifier
	effect = modifier_effect
	rules_reach = SeatScope.rules_reach(modifier)
	score_reach = SeatScope.score_reach(modifier)


## Returns true when its rule and rank hooks apply to `seat`.
func builds_for(seat: int) -> bool:
	return SeatScope.reaches(rules_reach, effect.holder_seat, seat, Seats.NONE)


## Returns true when its scoring hooks score `seat`'s plays in a round with `landlord`.
func scores_for(seat: int, landlord: int) -> bool:
	return SeatScope.reaches(score_reach, effect.holder_seat, seat, landlord)


## Returns the run-order group for this entry's kind.
func order_group() -> int:
	match definition.kind:
		ModifierDef.Kind.DEBUFF:
			return GROUP_DEBUFF
		ModifierDef.Kind.BOSS_TWIST:
			return GROUP_BOSS
	return GROUP_CADRE
