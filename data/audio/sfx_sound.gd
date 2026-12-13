class_name SfxSound
extends Resource
## One sound effect: the audio event it answers and its takes, played round-robin so a frequent
## sound does not repeat the same recording twice in a row.

## The audio event the sound answers.
@export var id: String = ""
## The takes, played round-robin.
@export var streams: Array[AudioStream] = []
## Gain applied at runtime on top of the file's own level.
@export var volume_db: float = 0.0
## Each play shifts pitch by up to this many semitones either way.
@export var pitch_semitones: float = 0.0
## How many copies may overlap before the oldest is cut.
@export var voices: int = 2
