class_name EpilogueLine
extends RefCounted
## One epilogue line: its string key and the families it names. Families that get the same
## line share it; the line naming the dead belongs to no family.

## Roster IDs of the families on the line, in roster order; empty for the dead line.
var family_ids: Array[String] = []
## String key of the line's text.
var key: String
## Surname keys of the named families, in roster order; fills `{name}`, or `{names}` on
## the dead line.
var name_keys: Array[String] = []


func _init(line_key: String) -> void:
	key = line_key


## Adds a family to the line.
func add(family_id: String, surname_key: String) -> void:
	family_ids.append(family_id)
	name_keys.append(surname_key)
