class_name SeedGrainEffect
extends ModifierEffect
## Adds flat Grain to plays for each Quota met while held, for the holder and the holder's
## teammate. The count rises at the end of each of the player's met Quotas.

## Parameter key: flat Grain each Quota met adds.
const GRAIN: String = "grain"
## Memo key: Quotas met while held.
const MET: String = "met"


## Requires the Grain per Quota met.
func required_parameters() -> PackedStringArray:
	return PackedStringArray([GRAIN])


## Adds the Grain earned by the Quotas met so far.
func play_scored(context: PlayContext) -> void:
	context.add_grain += _grain()


## Counts the Quota if it was met.
func set_end(context: SetContext) -> void:
	if context.target_met:
		memo.add(MET, 1)
		memo.fire(parameters[GRAIN])


## Returns the Grain and Quotas met so far, with the Grain as the badge.
func state_values() -> Dictionary[String, Variant]:
	return {"grain": _grain(), "met": memo.value(MET), "count": _grain()}


func _grain() -> int:
	return parameters[GRAIN] * memo.value(MET)
