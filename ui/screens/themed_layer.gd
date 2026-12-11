class_name ThemedLayer
extends CanvasLayer
## A canvas layer holding one sheet that must stand over every lower layer in the window's
## own pixels, as the menu stands over the words' slips. A theme does not pass down through
## a layer, so the sheet takes the theme it would have had where the layer stands, the
## nearest one set on a Control above it, and takes it again whenever that one changes, as
## when the text size does (ADR 0034).

var _held: Control
var _from: Control = null


## A layer of the given number holding held, for its parent to add where it would have
## added held.
static func of(held: Control, number: int) -> ThemedLayer:
	var made: ThemedLayer = ThemedLayer.new()
	made.layer = number
	made._held = held
	made.add_child(held)
	return made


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


## The nearest Control above the layer with a theme of its own set, or null.
func _themed_above() -> Control:
	var at: Node = get_parent()
	while at != null:
		var control: Control = at as Control
		if control != null and control.theme != null:
			return control
		at = at.get_parent()
	return null
