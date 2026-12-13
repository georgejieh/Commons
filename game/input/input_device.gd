class_name InputDevice
extends RefCounted
## Tracks whether the player is using the mouse or keys and a pad, so views show the
## keyboard cursor only while keys or a pad are in use.

## How far a pad's stick must lean before it counts as the pad in use.
const STICK: float = 0.5


## Returns whether keys or a pad are in use after `event`, given `keys` for before it.
## Mouse motion or a mouse press switches to the mouse; a key, pad button or stick tilt
## switches to keys.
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
