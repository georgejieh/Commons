class_name RestingHand
extends RefCounted
## Keeps a stationary pointer from re-triggering a button's hover when it is re-enabled.
## When the button goes from disabled to enabled under the pointer, it emits mouse_exited;
## the pointer's next motion over it emits mouse_entered.

var _button: BaseButton
## Whether the button was disabled when it last drew.
var _off: bool = false
## Whether the pointer is over the button, per the signals emitted.
var _over: bool = false
## True while the pointer has rested on the button since it was re-enabled, without moving.
var _resting: bool = false


## Watches `button` for as long as it lives.
func _init(button: BaseButton) -> void:
	_button = button
	button.set_meta(&"resting_hand", self)
	button.draw.connect(_on_draw)
	button.gui_input.connect(_on_input)
	button.mouse_entered.connect(_on_over.bind(true))
	button.mouse_exited.connect(_on_over.bind(false))


# The engine redraws the button when it is enabled or disabled.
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
