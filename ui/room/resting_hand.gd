class_name RestingHand
extends RefCounted
## A pointer left resting where it was when a button came back to be used is not a reach
## for it (fix 16). When the button goes from off to on with the pointer already over it,
## the hand counts as gone from it (its mouse_exited is sent), and the pointer's first
## motion over it brings the hand back (mouse_entered). So the mug pressed and left under
## the pointer does not glow, or open, again when the next turn offers it; the first move
## of the hand does. Every listener to the hand, the glow among them, hears the same.

var _button: BaseButton
## Whether the button was off when it last drew.
var _off: bool = false
## Whether the pointer is over the button by the signals sent.
var _over: bool = false
## True while the pointer rests on the button since it came back, not moved since.
var _resting: bool = false


## Watches button for as long as it lives, made as the button is.
func _init(button: BaseButton) -> void:
	_button = button
	button.set_meta(&"resting_hand", self)
	button.draw.connect(_on_draw)
	button.gui_input.connect(_on_input)
	button.mouse_entered.connect(_on_over.bind(true))
	button.mouse_exited.connect(_on_over.bind(false))


# The engine draws the button again when it goes off or on.
func _on_draw() -> void:
	if _button.disabled == _off:
		return
	_off = _button.disabled
	if not _off and _over:
		_button.mouse_exited.emit()
		_resting = true


func _on_input(event: InputEvent) -> void:
	if _resting and event is InputEventMouseMotion:
		_button.mouse_entered.emit()


func _on_over(on: bool) -> void:
	_over = on
	_resting = false
