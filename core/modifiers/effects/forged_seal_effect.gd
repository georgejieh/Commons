class_name ForgedSealEffect
extends ModifierEffect
## Forged Seal: the holder's stamped cards add no Resentment when they score. It only
## reads the play, so previews match.


## Waives the Resentment the holder's stamped cards add as they score.
func play_scored(context: PlayContext) -> void:
	context.stamps_resented = false
