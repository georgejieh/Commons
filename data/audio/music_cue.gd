class_name MusicCue
extends Resource
## One music loop made of stems that share a timeline, so instruments can fade independently
## in sync. A cue with no stems is silent.

## The cue's ID, as `MusicScore` references it.
@export var id: String = ""
## Stem names, in the same order as `stems`: melody, counter, harmony, bass, percussion.
@export var stem_names: Array[String] = []
## The stems, one stream each, played together on one timeline.
@export var stems: Array[AudioStream] = []
## Beats per minute, measured from the audio. Cue changes land on a bar line.
@export var bpm: float = 84.0
## Beats in a bar.
@export var beats_per_bar: int = 4
## Seconds from the start of the file to the first downbeat, measured from the audio. Stems
## keep their leading silence, so bars count from here; the loop starts and ends on bar lines.
@export var downbeat: float = 0.0


## Returns true when the cue has stems to play.
func has_audio() -> bool:
	return not stems.is_empty()


## Returns the length of one bar in seconds.
func bar_seconds() -> float:
	return 60.0 / maxf(bpm, 1.0) * beats_per_bar
