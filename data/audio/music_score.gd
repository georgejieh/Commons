class_name MusicScore
extends Resource
## Chooses which cue plays for the board. Dread layers thin the stems as they rise; any layer
## stem name the cue lacks is played as an ambience bed by `AmbiencePlayer`.

## Every cue.
@export var cues: Array[MusicCue] = []
## ID of the cue that plays on a village board.
@export var village: String = "village_master"
## ID of the cue that plays while the player holds the landlord seat.
@export var landlord: String = "landlord_master"
## ID of the slower cue that takes over at `famine_mid_at`.
@export var famine_mid: String = "famine_mid"
## ID of the slowest cue, which takes over at `famine_high_at`.
@export var famine_high: String = "famine_high"
## Famine layer weight (0 to 1) at which the middle cue takes over.
@export var famine_mid_at: float = 0.5
## Famine layer weight (0 to 1) at which the slowest cue takes over.
@export var famine_high_at: float = 0.85
## Seconds a stem takes to fade fully in or out.
@export var fade_seconds: float = 3.0


## Returns the cue with this ID, or null.
func cue(cue_id: String) -> MusicCue:
	for each: MusicCue in cues:
		if each.id == cue_id:
			return each
	return null


## Returns the ID of the cue for the board. The landlord arrangement applies only while Famine is
## below the middle threshold.
func cue_for(famine_weight: float, landlord_seat: bool) -> String:
	if famine_weight >= famine_high_at:
		return famine_high
	if famine_weight >= famine_mid_at:
		return famine_mid
	return landlord if landlord_seat else village
