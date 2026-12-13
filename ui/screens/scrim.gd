class_name Scrim
extends ColorRect
## Full-screen dim layer behind a question (the rank picker, an opened envelope).
## It takes every click, so nothing on the page behind can be pressed.

## Colour of the dim; dark enough that what is over it stands out from the page.
const DIM: Color = Color(0.02, 0.015, 0.01, 0.86)


func _init(dim: Color = DIM) -> void:
	color = dim
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
