class_name VoicePlan
extends RefCounted
## Precomputed timing for one spoken line: when each character appears, and when each
## letter sound plays, at what pitch and volume.

## Seconds from the line's start at which each character of the shown text appears.
var reveal: PackedFloat32Array = PackedFloat32Array()
## Letter sounds in order, one lower-case letter per sound.
var letters: PackedStringArray = PackedStringArray()
## Seconds from the line's start at which each letter sound starts, parallel to letters.
var times: PackedFloat32Array = PackedFloat32Array()
## Pitch scale of each letter sound, parallel to letters.
var pitches: PackedFloat32Array = PackedFloat32Array()
## Volume in decibels of each letter sound, parallel to letters.
var volumes_db: PackedFloat32Array = PackedFloat32Array()
## Seconds until the line ends, including the trailing pause.
var length: float = 0.0
