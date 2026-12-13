class_name RoundContext
extends RefCounted
## Passed to the round-start and round-end hooks.

## Value of `swap_cap` while no hook caps the round's plot swaps.
const NO_CAP: int = -1

## The round's landlord seat.
var landlord: int
## Winning seat; Seats.NONE at round start.
var winner: int
## How the round ended; not meaningful at round start.
var finish: RoundEvent.Finish
## At round end: multiplies the peasants' totals before they fill the Commons; hooks may modify it.
var commons_scale: float = 1.0

## At round start, after the kitty and before the plot swap: the round, so a debuff can move
## cards between hands. Null outside a round.
var round_state: RoundState = null
## The round's seat rules at round start; null outside a round.
var table: SeatRules = null
## The deal stream, for debuffs that draw while moving cards; null outside a round.
var stream: RandomStream = null
## The debuff that came into force this round, or null; lets an effect act once on arrival.
var arrived: ModifierEffect = null
## At round start: maximum private-plot swaps this round, or NO_CAP; hooks may modify it.
var swap_cap: int = NO_CAP
## At round start: how many plot cards are destroyed; hooks may modify it.
var seize_plot: int = 0
## Every move `trade` made, in order, for the run to log.
var moves: Array[CardPass] = []

## At round end: the holder banks nothing this round; hooks may set it.
var bank_voided: bool = false
## At round end: percent of the holder's bank that is taken; hooks may modify it.
var tax_percent: int = 0
## At round end: meter table rows to raise; hooks may modify it.
var meter_sources: Array[String] = []
## At round end: the cards the landlord still holds.
var landlord_cards: int = 0
## At round end: Famine the round removes from the player's meter; hooks may modify it.
var famine_fall: int = 0


func _init(
	landlord_value: int,
	winner_value: int,
	finish_value: RoundEvent.Finish,
) -> void:
	landlord = landlord_value
	winner = winner_value
	finish = finish_value


## Caps the round's plot swaps at `limit`, keeping any lower cap.
func cap_swaps(limit: int) -> void:
	swap_cap = limit if swap_cap == NO_CAP else mini(swap_cap, limit)


## Swaps cards between two seats through the round, keeping the public kitty consistent,
## and records both moves as made by the debuff `cause`.
func trade(cause: String, seat_a: int, ids_a: Array[int], seat_b: int, ids_b: Array[int]) -> void:
	var reason: RoundState.Reason = round_state.trade(seat_a, ids_a, seat_b, ids_b)
	assert(reason == RoundState.Reason.OK, "A debuff's trade was refused")
	moves.append(CardPass.new(seat_a, seat_b, ids_a, cause))
	moves.append(CardPass.new(seat_b, seat_a, ids_b, cause))


## Returns true when `seat`'s side lost the finished round.
func side_lost(seat: int) -> bool:
	if winner == Seats.NONE:
		return false
	return (seat == landlord) != (winner == landlord)
