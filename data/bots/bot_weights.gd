class_name BotWeights
extends Resource
## The numbers behind bot play.

## Most positions the minimum-hands search remembers in one decision.
@export var memo_cap: int
## Cost, in hands, of each round still needed.
@export var round_penalty: float
## Subtracted from a group's top rank, in ranks, so low cards are worth less than nothing.
@export var rank_offset: float
## Added to a group's value, indexed by `Pattern.Type`.
@export var type_bonus: PackedFloat32Array
## Value of emptying the hand. Larger than any hand's value.
@export var win_value: float
## An opponent on this many cards or fewer must be stopped.
@export var block_cards: int
## A landlord on this many cards or fewer opens the peasants' bomb gate.
@export var runaway_cards: int
## The upstream seat tops a teammate's card below this rank.
@export var weak_teammate_rank: int
## The lowest rank the upstream seat blocks with.
@export var block_low_rank: int
## Bid points each big joker held adds to a hand's worth.
@export var big_joker_points: float
## Bid points each small joker held adds.
@export var small_joker_points: float
## Bid points each 2 held adds.
@export var two_points: float
## Bid points each ace held adds.
@export var ace_points: float
## Bid points each bomb held adds.
@export var bomb_points: float
## Bid points holding both jokers adds.
@export var rocket_points: float
## Bid points each wild card held adds while a rank is wild, counted from the value of a 2.
## Unused while no rank is wild.
@export var wild_card_points: float
## A hand that splits into fewer plays than this is well shaped; each play under it adds
## `shape_points`.
@export var shape_par_hands: float
## Bid points each play under `shape_par_hands` adds.
@export var shape_points: float
## Bid points a hand needs for a bot to call for the landlord seat.
@export var call_threshold: float
## Bid points a hand needs for a bot to grab the seat from a caller.
@export var grab_threshold: float
## Scales the threshold for the last seat to decide.
@export var last_bidder_factor: float
## Lowest share of deals (0 to 1) that should find a landlord; the bidding test holds the bots to
## it.
@export var bid_rate_low: float
## Highest share of deals (0 to 1) that should find a landlord.
@export var bid_rate_high: float
## Share of the deals, in wins, by which a ranked play must beat the policy's for an Expert
## to take it, so noise cannot.
@export var expert_margin: float
## Most rollouts a ranking of one villager decision plays.
@export var rank_budget: int
## Deals each play is rolled out on in a ranking's first round.
@export var rank_first: int
## Fewest plays a ranking keeps after halving the plays left.
@export var rank_keep: int
## Candidate deals an Expert's ranking draws for each deal it keeps, weighed by how well they
## explain the plays so far.
@export var infer_oversample: int
## Weight a candidate deal keeps for each past decision where the rollout policy passes and
## the seat played, or the other way round.
@export var infer_doubt: float
## Weight a candidate deal keeps for each past decision where the rollout policy and the seat
## both played, but not the same play.
@export var infer_partial: float
## Most deals an Expert's ranking keeps for one decision once a play has been made. Before
## the first play there is nothing to weigh deals by, and none are dropped.
@export var infer_pool: int
## Number of actions (plays and passes) after which a rollout counts as a loss.
@export var search_step_limit: int
