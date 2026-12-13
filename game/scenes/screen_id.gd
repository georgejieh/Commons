class_name ScreenId
extends RefCounted
## IDs of the screens, which App maps to scenes. This class has no dependencies, so tools
## without the autoloads can use it. The IDs are strings so they appear as themselves in logs
## and frame names, and tutorial step data can name a screen.

## The title, where a session starts and every run ends.
const TITLE: String = "title"
## Sheet shown before each Set: its type, target, seats and debuff ladder.
const SET_INTRO: String = "set_intro"
## The card table, where rounds are played.
const TABLE: String = "table"
## The Quota report after a Set.
const SET_SUMMARY: String = "set_summary"
## The state store between Sets.
const STORE: String = "store"
## End of the demo's Year.
const YEAR_SUMMARY: String = "year_summary"
## Settings for volume, motion, card backs and the family's name.
const SETTINGS: String = "settings"
## Key bindings for table actions, opened from Settings.
const CONTROLS: String = "controls"
## Window mode and size, opened from Settings.
const WINDOW: String = "window"
## Credits and licences, opened from the title.
const CREDITS: String = "credits"
## The demo's final page.
const DEMO_COMPLETE: String = "demo_complete"
## What the player has seen each villager do in this run.
const DOSSIER: String = "dossier"
## Content note shown once, before the first title.
const CONTENT_NOTE: String = "content_note"
## Run setup: household and stake selection before a run starts.
const RUN_SETUP: String = "run_setup"
## Summary of the last finished round, opened from the table's menu.
const ROUND_SUMMARY: String = "round_summary"
## The black market, reached from the state store and built from the store's script.
const BLACK_MARKET: String = "black_market"
## Report shown in place of the store after a mid Denunciation.
const REEDUCATION: String = "reeducation"
## How a full run ended.
const ENDING: String = "ending"
## Every item either shop sells, unlocked or locked.
const COLLECTION: String = "collection"
## What each Quota left behind, and the family's past generations.
const VILLAGE_HISTORY: String = "village_history"
## First-launch offer to play the tutorial.
const ARRIVAL: String = "arrival"
## Family surname entry, shown on a first launch.
const SURNAME: String = "surname"
