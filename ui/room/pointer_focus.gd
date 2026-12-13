class_name PointerFocus
extends RefCounted
## Keeps focus for keyboard and pad use only: a pointer press releases the focus it gave,
## so a pressed control does not keep glowing. Hover glow is unaffected.


## Releases `control`'s focus after a pointer press; connect to its gui_input, bound to
## `control`. Focus from keys, pad or code stays.
static func drop(event: InputEvent, control: Control) -> void:
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		control.release_focus()


## Releases focus held by any descendant of `parent`, so keys and pad start from the default.
static func drop_within(parent: Control) -> void:
	if not parent.is_inside_tree():
		return
	var held: Control = parent.get_viewport().gui_get_focus_owner()
	if held != null and parent.is_ancestor_of(held):
		held.release_focus()
