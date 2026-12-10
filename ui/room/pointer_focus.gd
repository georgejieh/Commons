class_name PointerFocus
extends RefCounted
## The focus is where the keys and the pad are, and only there: a press with the pointer
## leaves no focus behind it, so a thing pressed by the hand does not glow again each time
## it is offered (fix 15b). The hand's own glow, on hover, is untouched.


## Lets control go of the focus a pointer press gave it; connect to its gui_input, bound to
## control. Focus given by the keys, the pad or the code stays.
static func drop(event: InputEvent, control: Control) -> void:
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		control.release_focus()


## Takes the focus from whatever under parent holds it, as at a turn's start, so the keys
## and the pad start where they started the first turn.
static func drop_within(parent: Control) -> void:
	if not parent.is_inside_tree():
		return
	var held: Control = parent.get_viewport().gui_get_focus_owner()
	if held != null and parent.is_ancestor_of(held):
		held.release_focus()
