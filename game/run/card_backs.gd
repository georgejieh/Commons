class_name CardBacks
extends RefCounted
## The card back the player has chosen. The choice is a setting; which designs are open
## depends on the profile's finished runs. A design whose art is pending is never open, and
## a choice that is not open falls back to the first design.

## Every card back design.
const POOL: CardBackPool = preload("res://data/ui/card_backs/card_backs.tres")
## The setting that holds the chosen design's id.
const SETTING: String = "card_back"


## True when `design` can be chosen after `finished_runs` finished runs.
static func is_open(design: CardBackDef, finished_runs: int) -> bool:
	return not design.art_pending and finished_runs >= design.finished_runs


## Returns the design for `back_id` if it is open, else the first design.
static func chosen(back_id: String, finished_runs: int) -> CardBackDef:
	var design: CardBackDef = POOL.back(back_id)
	if design != null and is_open(design, finished_runs):
		return design
	return POOL.backs[0]


## Returns the design in use, from the setting and the saved profile.
static func current() -> CardBackDef:
	return chosen(choice(), profile_runs())


## Returns the saved profile's finished-run count.
static func profile_runs() -> int:
	return Profile.read(Saves.profile_service()).finished_runs


## Returns the chosen design's id as stored in the settings.
static func choice() -> String:
	return str(Settings.value(SETTING))


## Returns the text shown in place of a locked design's name: runs still needed, or that
## its art is pending once the runs are done.
static func locked_line(design: CardBackDef, finished_runs: int) -> String:
	if finished_runs < design.finished_runs:
		return UnlockSheet.runs_line(design.finished_runs - finished_runs)
	return TranslationServer.translate("cardback.pending")


## Returns the picture of `design` for the seat panels at the current art stage.
static func picture(design: CardBackDef) -> Texture2D:
	var first: CardBackDef = POOL.backs[0]
	return ArtStages.resolve(design.art if design.art != null else first.art)
