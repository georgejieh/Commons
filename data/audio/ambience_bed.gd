class_name AmbienceBed
extends Resource
## One looping ambience track (room tone, wind, drone, whispers, and so on). Dread layers
## reference it by ID in `audio_stems` and raise it as they rise; it is silent on a clean board.

## The bed's ID, as dread layers reference it.
@export var id: String = ""
## A seamless loop: the WAV imports with looping on for the whole file.
@export var stream: AudioStream
## Gain applied at runtime on top of the file's own level.
@export var volume_db: float = 0.0
## Maps a referencing layer's weight (0 to 1) to the bed's level (0 to 1): points sorted by x,
## as in `HorrorLayer.response`.
@export var response: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(1, 1)])
