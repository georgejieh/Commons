class_name StateMoves
extends Resource
## How a villager family's own states move its personality levels while they hold (ADR
## 0049; honesty's since ADR 0048): for each band of its hunger and of its watch, the whole
## levels a trait moves by, keyed by the trait's name as VillageDrift.TRAITS names them. A
## trait a band does not name stays where it is. A move as long as the level scale, or
## longer, sets the trait at that end, so the watch's move starts from there.

## While the family is hungry.
@export var hungry: Dictionary[String, int] = {}
## While the family is starving.
@export var starving: Dictionary[String, int] = {}
## While the family is watched ("Under review").
@export var watched: Dictionary[String, int] = {}
## While the family is marked for reeducation.
@export var marked: Dictionary[String, int] = {}
