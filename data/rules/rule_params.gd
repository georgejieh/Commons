class_name RuleParams
extends Resource
## The numbers and switches a `RuleSet` is built from.

## Fewest cards in a straight.
@export var min_straight_length: int
## Fewest pairs in a run of pairs.
@export var min_pair_chain_length: int
## Fewest triples in an airplane.
@export var min_airplane_length: int
## Whether a 2 may be part of a straight, a run of pairs or an airplane.
@export var two_may_chain: bool
## Whether a triple or an airplane may carry single cards as wings.
@export var single_wings_allowed: bool
## Whether a triple or an airplane may carry pairs as wings.
@export var pair_wings_allowed: bool
## Whether a pair may fill two single wings, so 4-4-4-5-5-5-9-9 is legal (Pagat rules).
@export var single_wings_may_pair: bool
## Whether a joker or a 2 may be a wing.
@export var joker_or_two_may_be_wing: bool
## Whether both jokers may be kickers, on wings or on a quad. Pagat rules say never.
@export var rocket_may_be_kicker: bool
## Whether four of a kind may carry two single cards.
@export var four_two_singles_allowed: bool
## Whether four of a kind may carry two pairs.
@export var four_two_pairs_allowed: bool
## Whether the two single cards carried by four of a kind may share a rank.
@export var four_two_singles_may_share_rank: bool
## Whether five or more of a kind is a bomb.
@export var five_plus_is_bomb: bool
## Ranks that are wild: a card of one stands in for any rank.
@export var wild_ranks: Array[int]
## Whether the rocket beats a bomb made with wild cards.
@export var rocket_above_wild_bomb: bool
## Whether an anti-spring applies its score multiplier, as a spring does (see `ScoreParams`).
@export var anti_spring_doubles: bool
## Hand sizes that are announced to the table.
@export var announce_at: Array[int]
## Whether, on its first chance to pass in a round, the seat must play if anything beats the
## table (Night Shift).
@export var must_answer_once: bool = false
## Whether every other seat sees the seat's hand (Glass Walls).
@export var hand_shown: bool = false


## Returns a copy that shares no arrays with this one, since `duplicate()` shares them.
func copy() -> RuleParams:
	var result: RuleParams = duplicate()
	result.wild_ranks = wild_ranks.duplicate()
	result.announce_at = announce_at.duplicate()
	return result
