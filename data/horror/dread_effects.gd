class_name DreadEffects
extends Resource
## Thresholds and sizes of the four slow effects: eyes on the card backs, hand tremble, names
## leaving the wall roster, and speech turning to slogans. Each effect's weight comes from the
## `HorrorLayer`s that name it, gated by corruption stage.

## Name of the eyes-on-card-backs effect, as a `HorrorLayer` names it.
const EYES: String = "back_eyes"
## Name of the hand tremble effect.
const TREMBLE: String = "tremble"
## Name of the effect that removes names from the wall roster.
const ROSTER: String = "roster"
## Name of the effect that turns speech into slogans.
const SLOGANS: String = "slogans"
## Every effect name, in the order above.
const NAMES: Array[String] = [EYES, TREMBLE, ROSTER, SLOGANS]

@export_group("Eyes on the card backs")
## Ink strength of the eye at full weight; it is drawn fainter below that.
@export var eye_ink: float = 0.75
## Weight from which the eye turns toward the pointer; below it the eye looks ahead.
@export var eyes_follow_at: float = 0.45
## Fraction of the remaining distance to the pointer that the gaze closes each second.
@export var eyes_follow_rate: float = 2.5

@export_group("The hand's tremble")
## Maximum shake of a trembling card's print in each direction at full weight, in pixels.
@export var tremble_px: float = 2.0
## Shake frequency, in shakes per second.
@export var tremble_hz: float = 7.0

@export_group("The wall roster")
## Share of the roster's names that are gone at full weight.
@export var roster_vanish: float = 0.6
## How much of the first name must be gone (0 to 1) before the roster appears on the wall.
@export var roster_begins: float = 0.5

@export_group("Slogans")
## Weight from which villagers' lines start turning into slogans; all are slogans at full weight.
@export var slogan_at: float = 0.35
## Weight from which a slogan is spoken by two villagers at once.
@export var unison_at: float = 0.8


## Returns the share of the eye's gaze that turns toward the pointer at `weight`.
func follow_share(weight: float) -> float:
	return clampf((weight - eyes_follow_at) / maxf(0.001, 1.0 - eyes_follow_at), 0.0, 1.0)


## Returns the share of villagers' lines that are slogans at `weight`.
func slogan_share(weight: float) -> float:
	return clampf((weight - slogan_at) / maxf(0.001, 1.0 - slogan_at), 0.0, 1.0)


## Returns how many of `count` names are fading or gone at `weight`; a fraction is a half-gone
## name.
func names_gone(weight: float, count: int) -> float:
	return clampf(weight, 0.0, 1.0) * roster_vanish * count


## Returns true once enough of the first of `count` names is gone at `weight` for the roster to
## appear.
func roster_shows(weight: float, count: int) -> bool:
	return names_gone(weight, count) >= roster_begins
