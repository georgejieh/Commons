class_name SeatScope
extends RefCounted
## Decides which seats a modifier acts for. Rule and rank hooks of purchased Cadres and
## Reforms build only the holder's seat. A Cadre's scoring hooks pay on the holder's plays,
## and on the teammate's when the holder is a peasant and the definition counts for them.
## Debuffs and boss twists act on every seat. The stack checks this before running a seat
## hook.

## How far a modifier acts: TABLE for every seat, HOLDER for the holder's seat alone, SIDE
## for the holder's and, as a peasant, the teammate's.
enum Reach { TABLE, HOLDER, SIDE }


## Returns the reach of a definition's build_ruleset and build_rank_map hooks: the holder
## for anything the player buys, every seat for a debuff or boss twist.
static func rules_reach(definition: ModifierDef) -> Reach:
	match definition.kind:
		ModifierDef.Kind.DEBUFF, ModifierDef.Kind.BOSS_TWIST:
			return Reach.TABLE
	return Reach.HOLDER


## Returns the reach of a definition's play_scored and card_scored hooks.
static func score_reach(definition: ModifierDef) -> Reach:
	if definition.kind != ModifierDef.Kind.CADRE:
		return Reach.TABLE
	return Reach.SIDE if definition.counts_for_teammate else Reach.HOLDER


## Returns true when an effect of this reach, held by `holder`, acts for `seat` in a round
## with this `landlord`. A landlord of Seats.NONE means outside a round, with no teammates.
static func reaches(reach: Reach, holder: int, seat: int, landlord: int) -> bool:
	match reach:
		Reach.TABLE:
			return true
		Reach.HOLDER:
			return seat == holder
	return seat == holder or are_teammates(holder, seat, landlord)


## Returns true when both seats are this round's peasants and not the same seat.
static func are_teammates(holder: int, seat: int, landlord: int) -> bool:
	return seat != Seats.NONE and seat == Seats.teammate(holder, landlord)


## Returns true when the seat is a peasant in a round whose landlord is known.
static func is_peasant(seat: int, landlord: int) -> bool:
	return landlord != Seats.NONE and seat != Seats.NONE and seat != landlord
