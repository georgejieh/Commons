class_name RackRow
extends HBoxContainer
## The rack's things in a row from its left end (ADR 0046). The row keeps to the room it
## is given, left of the corner Menu holds: when its things grow at a larger text size,
## or the corner takes a quiet control too, the gaps between them narrow, never below
## LEAST, so nothing is pushed off the rack or under Menu.

## The narrowest gap between two things, in pixels.
const LEAST: int = 6

## How wide the row may be, in pixels.
var room: float = 0.0:
	set(value):
		room = value
		queue_sort()
## The gap between things when there is room for it, in pixels.
var widest: int = 18


func _notification(what: int) -> void:
	if what == NOTIFICATION_PRE_SORT_CHILDREN:
		_fit()


## Sets the gap the things leave between them, as wide as the room allows.
func _fit() -> void:
	var things: int = 0
	var wide: float = 0.0
	for child: Node in get_children():
		var thing: Control = child as Control
		if thing == null or not thing.visible:
			continue
		things += 1
		wide += thing.get_combined_minimum_size().x
	var gap: int = widest
	if things > 1:
		gap = clampi(floori((room - wide) / float(things - 1)), LEAST, widest)
	if get_theme_constant("separation") != gap:
		add_theme_constant_override("separation", gap)
	size.x = room
