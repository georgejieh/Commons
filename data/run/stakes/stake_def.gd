class_name StakeDef
extends Resource
## One stake: a harder rule set that keeps every rule of the stakes below it. A stake's effect
## is the sum of its own and every lower stake's (`RunStakes.total`).

## The ID the profile records it by.
@export var id: String
## String key of its name.
@export var name_key: String
## String key of its rule line, filled from `text_values()`.
@export var text_key: String
## Percent by which every Quota's target rises.
@export var target_percent: int = 0
## Number of Cadre slots removed from the state store.
@export var store_slot_cut: int = 0
## Famine the run starts with.
@export var famine: int = 0
## Denunciation the run starts with.
@export var denunciation: int = 0
## Extra audit die faces that trigger an audit, still capped.
@export var audit_faces: int = 0
## Extra severity every debuff ladder may spend.
@export var ladder_severity: int = 0


## Returns the numbers its rules line prints, keyed by the names the string table fills in.
func text_values() -> Dictionary[String, Variant]:
	return {
		"percent": target_percent,
		"slots": store_slot_cut,
		"famine": famine,
		"denunciation": denunciation,
		"faces": audit_faces,
		"severity": ladder_severity,
	}
