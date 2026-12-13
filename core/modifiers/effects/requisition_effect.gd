class_name RequisitionEffect
extends ModifierEffect
## Boss: the holder's Bombs and Rockets score nothing.


## Sets the score of the holder's Bombs and Rockets to zero.
func play_scored(context: PlayContext) -> void:
	if context.seat != holder_seat:
		return
	if context.pattern.is_bomb():
		context.total_scale = 0.0
