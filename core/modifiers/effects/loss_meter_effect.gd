class_name LossMeterEffect
extends ModifierEffect
## Loss meter debuffs: each round the holder's side loses, a meter rises by a full band.
## Big-Character Poster raises Denunciation; Hungry Winter raises Famine.

var _source: String


func _init(meter_source: String) -> void:
	_source = meter_source


## Returns the meter table row a lost round raises.
func source() -> String:
	return _source


## Marks the meter row for a rise when the holder's side lost the round.
func round_end(context: RoundContext) -> void:
	if context.side_lost(holder_seat):
		context.meter_sources.append(_source)
