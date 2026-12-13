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
## How many top candidate plays an Expert search rolls out.
@export var expert_candidates: int
## How many sampled deals of the unseen cards an Expert search rolls out each candidate over.
@export var expert_samples: int
## Share of the samples by which a rival must beat the policy's play to overturn it, so noise
## cannot.
@export var expert_margin: float
## Fewer finished samples than this keep the policy's play.
@export var expert_min_samples: int
## Time the live game gives one Expert decision, in microseconds. At the deadline the search
## starts no more samples.
@export var expert_deadline_usec: int
## How long past the deadline a running sample may continue, in microseconds. After that it is
## abandoned, which keeps a decision under 400 ms on any machine.
@export var expert_grace_usec: int
## Number of actions (plays and passes) after which a rollout counts as a loss.
@export var search_step_limit: int
