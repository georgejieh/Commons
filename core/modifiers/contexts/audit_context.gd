class_name AuditContext
extends RefCounted
## Passed to the audit hook before declared needs are checked.

## Number of audit die faces that trigger a check; hooks may change it.
var faces: int


func _init(
	faces_value: int,
) -> void:
	faces = faces_value
