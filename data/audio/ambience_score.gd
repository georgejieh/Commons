class_name AmbienceScore
extends Resource
## The ambience beds and their mixing: crossfades, ducking under sound effects and voices, and
## beds that go quiet when the player plays a card.

## Every bed.
@export var beds: Array[AmbienceBed] = []
## Whether the beds play at all. Off while the table has no music, since beds alone sound like a
## fault.
@export var plays: bool = true
## Seconds a bed takes to fade fully in or out, on top of the board's own easing.
@export var fade_seconds: float = 4.0
## Names of the sound effects the beds duck under.
@export var duck_events: Array[String] = []
## Depth of the duck, in decibels.
@export var duck_db: float = -8.0
## Seconds the duck takes to reach its depth.
@export var duck_attack_seconds: float = 0.08
## Seconds the duck holds after the effect starts.
@export var duck_hold_seconds: float = 0.4
## Seconds the beds take to return to full level.
@export var duck_release_seconds: float = 1.5
## IDs of the beds that go quiet when the player plays a card, then return.
@export var hush_beds: Array[String] = []
## Seconds those beds take to go quiet.
@export var hush_attack_seconds: float = 0.15
## Seconds they stay quiet.
@export var hush_hold_seconds: float = 2.5
## Seconds they take to return.
@export var hush_release_seconds: float = 3.0
## Threshold of the compressor on the ambience bus, keyed by the Voice bus so beds duck while a
## villager speaks: the voice level, in decibels, above which it compresses.
@export var voice_threshold_db: float = -30.0
## Compression ratio of that compressor.
@export var voice_ratio: float = 6.0
## Attack time of that compressor, in microseconds.
@export var voice_attack_us: float = 2000.0
## Release time of that compressor, in milliseconds.
@export var voice_release_ms: float = 400.0


## Returns the bed with this ID, or null.
func bed(bed_id: String) -> AmbienceBed:
	for each: AmbienceBed in beds:
		if each.id == bed_id:
			return each
	return null


## Returns a compressor for the ambience bus, sidechained to `voice_bus`.
func voice_duck(voice_bus: String) -> AudioEffectCompressor:
	var duck: AudioEffectCompressor = AudioEffectCompressor.new()
	duck.sidechain = voice_bus
	duck.threshold = voice_threshold_db
	duck.ratio = voice_ratio
	duck.attack_us = voice_attack_us
	duck.release_ms = voice_release_ms
	return duck
