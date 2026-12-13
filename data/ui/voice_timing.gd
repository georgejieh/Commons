class_name VoiceTiming
extends Resource
## How a villager's babble is timed and pitched, shared by every voice. The same numbers lay out
## a line in `tools/voice_proto/voice_synth.py`.

## Profiles give pace in syllables per second; a syllable is about this many letters.
@export var letters_per_syllable: float = 2.6
## Pause after each of these characters, in letter lengths.
@export var pauses: Dictionary[String, float] = {
	" ": 0.5, ",": 2.5, ".": 4.0, "!": 4.0, "?": 4.0, ";": 3.0, ":": 3.0
}
## Extra pause after a trailing "...", in letter lengths.
@export var trail_pause: float = 6.0
## Total pitch drop across a sentence, from its first word to its last.
@export var declination: float = 0.1
## Words of this many letters or more tend to carry the stress.
@export var long_word: int = 4
## Per-word pitch step range around 0 for words of `long_word` letters or more.
@export var long_accent: Vector2 = Vector2(0.04, 0.14)
## Per-word pitch step range around 0 for words shorter than `long_word`.
@export var short_accent: Vector2 = Vector2(-0.07, 0.04)
## Each letter's fixed pitch wobble, as a fraction.
@export var wobble: float = 0.04
## The last word's pitch at its start (x) and end (y), by sentence ending.
@export var endings: Dictionary[String, Vector2] = {
	".": Vector2(1.0, 0.85),
	"?": Vector2(1.0, 1.35),
	"!": Vector2(1.18, 1.0),
	"...": Vector2(0.95, 0.6),
}
## Each ending's loudness (x) and pace (y) scale.
@export var ending_drive: Dictionary[String, Vector2] = {
	".": Vector2(1.0, 1.0),
	"?": Vector2(1.0, 1.0),
	"!": Vector2(1.25, 1.2),
	"...": Vector2(0.8, 0.75),
}
## Mood to scales for pitch range (x), pace (y), loudness (z) and overall pitch (w).
## "slogan" is flat: no word steps, no wobble, no ending shape.
@export var moods: Dictionary[String, Vector4] = {
	"": Vector4(1.0, 1.0, 1.0, 1.0),
	"calm": Vector4(0.8, 0.95, 0.9, 1.0),
	"eager": Vector4(1.3, 1.15, 1.1, 1.05),
	"sour": Vector4(0.7, 0.95, 0.95, 0.93),
	"sly": Vector4(1.1, 0.9, 0.85, 1.0),
	"tired": Vector4(0.6, 0.8, 0.8, 0.95),
	"slogan": Vector4(0.0, 0.9, 1.0, 1.0),
}
## Fraction of its pace the voice loses at full dread.
@export var dread_slow: float = 0.3
## Fraction of its pitch range the voice loses at full dread.
@export var dread_narrow: float = 0.5
## Fraction of its loudness the voice loses at full dread.
@export var dread_quiet: float = 0.4
