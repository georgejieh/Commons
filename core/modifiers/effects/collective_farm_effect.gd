class_name CollectiveFarmEffect
extends ModifierEffect
## Collective Farm: a peasant's Pair also adds the Grain of the teammate's last play this
## round, if any. Applies to the holder and the holder's teammate only (SeatScope), so a
## landlord holding it gains nothing.


## Adds the teammate's last Grain to a peasant's Pair, once the teammate has played.
func play_scored(context: PlayContext) -> void:
	if context.pattern.type != Pattern.Type.PAIR:
		return
	var teammate: int = context.teammate()
	if teammate == Seats.NONE or context.seat_plays.size() <= teammate:
		return
	if context.seat_plays[teammate] > 0:
		context.add_grain += context.seat_grain[teammate]
