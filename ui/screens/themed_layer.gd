class_name ThemedLayer
extends CanvasLayer
## Canvas layer holding one control that must draw over every lower layer in window pixels.
## A theme does not pass through a layer, so the control copies the nearest theme set on a
## Control above the layer, and updates when that theme changes (such as a text size change).

var _held: Control
var _from: Control = null


## Layer number `number` holding `held`; the caller adds it where it would have added `held`.
static func of(held: Control, number: int) -> ThemedLayer:
	var themed: ThemedLayer = ThemedLayer.new()
	themed.layer = number
	themed._held = held
	themed.add_child(held)
	return themed


func _enter_tree() -> void:
	_from = _themed_above()
	if _from != null:
		_from.theme_changed.connect(_follow)
	_follow()


func _exit_tree() -> void:
	if _from != null and _from.theme_changed.is_connected(_follow):
		_from.theme_changed.disconnect(_follow)
	_from = null


func _follow() -> void:
	_held.theme = _from.theme if _from != null else null


## The nearest Control above the layer that has its own theme, or null.
func _themed_above() -> Control:
	var ancestor: Node = get_parent()
	while ancestor != null:
		var control: Control = ancestor as Control
		if control != null and control.theme != null:
			return control
		ancestor = ancestor.get_parent()
	return null
