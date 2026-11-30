class_name InputDevice
extends RefCounted
## Which the player is using now: the mouse, or keys and a pad. A view that marks the
## keyboard's and the pad's cursor shows it only while those are in use, so nothing marks a
## card under the hand of someone playing with the mouse.

## How far a pad's stick must lean before it counts as the pad in use.
const STICK: float = 0.5


## Whether keys or a pad are in use after event, given whether they were before it: a
## mouse button or a move of the mouse hands play to the mouse, a key or a pad's button or
## stick to the keys.
static func keys_after(event: InputEvent, keys: bool) -> bool:
	if event is InputEventMouseMotion:
		return false
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null:
		return keys and not click.pressed
	var key: InputEventKey = event as InputEventKey
	if key != null:
		return keys or key.pressed
	var pad: InputEventJoypadButton = event as InputEventJoypadButton
	if pad != null:
		return keys or pad.pressed
	var stick: InputEventJoypadMotion = event as InputEventJoypadMotion
	if stick != null:
		return keys or absf(stick.axis_value) >= STICK
	return keys
