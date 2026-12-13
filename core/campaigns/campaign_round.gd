class_name CampaignRound
extends RefCounted
## Campaign state for one round: a pending Letter, the seat forced to pass, Overfulfillment's
## stake and the round's debuff for Appeal. A new one starts each round.

## An Anonymous Letter used this turn, waiting for the player's play.
var letter_armed: bool = false
## The seat that must pass the play it answers, or Seats.NONE.
var forced_seat: int = Seats.NONE
## Overfulfillment: the bank is multiplied by `win_times` on a win and voided on a loss.
var staked: bool = false
## Factor a win multiplies the staked bank by; 1 until Overfulfillment sets it.
var win_times: int = 1
## This round's debuff from the ladder as held in the stack, or null if there is none.
var round_debuff: ActiveModifier = null
## ID of the debuff Appeal lifted, or an empty ID.
var lifted: String = RunState.NO_DEBUFF
