class_name Lineage
extends RefCounted
## What a finished run leaves the next: a kind (one of RunLineage's NONE, HEIRLOOM,
## LOYAL, LABEL) and that kind's values, as the profile stores them.

## The lineage kind; RunLineage.NONE for none.
var kind: String = RunLineage.NONE
## The kind's data: an heirloom's rank and suit, or the loyal families.
var values: Dictionary = {}


func _init(lineage_kind: String = RunLineage.NONE, lineage_values: Dictionary = {}) -> void:
	kind = lineage_kind
	values = lineage_values
