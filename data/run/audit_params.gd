class_name AuditParams
extends Resource
## How declared needs are audited before a Commons split. Each declaring seat rolls one die; a
## roll at or below the audit faces checks its claim. The audit hook can add faces, as the
## Work-Point Audit debuff does.

## Sides on the audit die.
@export var die_sides: int = 6
## Faces that trigger an audit, before the informer and the hook.
@export var base_faces: int = 1
## Faces added while a family in `informer_families` is in the village.
@export var informer_faces: int = 1
## Most faces an audit can have; below `die_sides`, so an audit is never certain.
@export var max_faces: int = 5
## IDs of the families whose presence in the village adds `informer_faces`.
@export var informer_families: Array[String] = ["zhou"]
## The face each declaring seat's die shows, in seat order, replacing its roll; empty rolls all
## dice. Set only by the tutorial, round by round.
@export var shown_faces: PackedInt32Array = PackedInt32Array()
