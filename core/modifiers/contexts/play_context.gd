class_name PlayContext
extends RefCounted
## Passed to the play-scored hook. It also runs for previews, so effects only read their
## CadreMemo here; counting belongs in the turn-taken hook.

## The seat making the play.
var seat: int
## True when that seat is the landlord.
var is_landlord: bool
## The play being scored.
var pattern: Pattern
## Added to the play's Grain before `add_zeal` is applied.
var add_grain: float
## Added to the play's Zeal before `mul_zeal` is applied.
var add_zeal: float
## Zeal multiplier, applied last.
var mul_zeal: float
## The seat's plays before this one in the round.
var plays_before: int = 0
## Grain before the hooks: the scored cards' values.
var grain: float = 0.0
## Grain per base rank, for effects that score cards the play does not contain.
var card_grain: Array[int] = []
## Printed ranks of the cards in the play's kickers; differs from the kicker ranks when a
## wild card is used.
var kicker_cards: PackedByteArray = PackedByteArray()
## Printed ranks of the cards the play scores, in play order.
var body_cards: PackedByteArray = PackedByteArray()
## The current Year, from 1, or 0 when the scorer was not given the run.
var year: int = 0
## False when a hook waives the Resentment the seat's stamped cards add as they score
## (Forged Seal); read after the play is scored.
var stamps_resented: bool = true
## Percent of its Rate the play keeps, rounded up; applied before the cap.
var rate_percent: int = 100
## Maximum Rate the play may score with.
var rate_cap: float = INF
## Multiplier for the finished total, applied after every other step and the cap.
var total_scale: float = 1.0
## The round's landlord, or Seats.NONE outside a round.
var landlord: int = Seats.NONE
## Cards left in the seat's hand once this play is made, or -1 when unknown.
var cards_left: int = -1
## Each seat's plays so far this round. Empty when the scorer was not given the round.
var seat_plays: PackedInt32Array = PackedInt32Array()
## Each seat's Grain from its last play this round. Empty when the scorer was not given the
## round.
var seat_grain: PackedFloat64Array = PackedFloat64Array()


func _init(
	seat_value: int,
	is_landlord_value: bool,
	pattern_value: Pattern,
	add_grain_value: float,
	add_zeal_value: float,
	mul_zeal_value: float,
) -> void:
	seat = seat_value
	is_landlord = is_landlord_value
	pattern = pattern_value
	add_grain = add_grain_value
	add_zeal = add_zeal_value
	mul_zeal = mul_zeal_value


## Returns the other peasant's seat when this seat is a peasant, else Seats.NONE.
func teammate() -> int:
	return Seats.teammate(seat, landlord)
