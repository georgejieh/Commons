class_name SaveLoad
extends RefCounted
## Result of reading a save: its status, data, extras and notice. A tampered file (sealed
## schema with a missing or wrong seal) still loads because its shape is valid.
## NEWER_VERSION marks a save from a newer build, which is kept and never overwritten.

## Outcome of a read: the save, the save restored from its backup, neither readable, no
## file, or a save from a newer build.
enum Status { OK, RESTORED_FROM_BACKUP, UNREADABLE, MISSING, NEWER_VERSION }

## Outcome of the read.
var status: Status
## The save's data, or empty if it could not be read.
var data: Dictionary
## String key of the notice to show the player, or empty for none.
var notice_key: String
## Extra values stored beside the data under the same seal.
var extras: Dictionary = {}
## True when the file's seal was missing or wrong at a schema that seals.
var tampered: bool = false
## The seal computed from the file's values, which identifies a tampered file; empty
## otherwise.
var seal: String = ""


func _init(load_status: Status, loaded: Dictionary = {}, key: String = "") -> void:
	status = load_status
	data = loaded
	notice_key = key
