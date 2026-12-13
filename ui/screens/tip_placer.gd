class_name TipPlacer
extends Node
## Moves the engine's tooltips beside the control they explain, as SlipPlacer does for
## slips, instead of at the pointer where they would cover it. One instance watches the
## whole tree.

## Theme type variation the engine gives its tooltip panel.
const VARIATION: StringName = &"TooltipPanel"
## Gap in pixels between a tooltip and the control it explains.
const GAP: float = 10.0
## Margin in pixels a tooltip keeps from the screen edge.
const EDGE: float = 12.0


func _ready() -> void:
	get_tree().node_added.connect(_on_added)


## Moves `panel` beside the control it belongs to; ignores anything that is not a tooltip.
func settle(panel: Window) -> void:
	if not is_instance_valid(panel) or not _is_tooltip(panel):
		return
	var owner_control: Control = panel.get_parent() as Control
	if owner_control == null or not owner_control.is_inside_tree():
		return
	var tipped: SlipTip = owner_control as SlipTip
	if tipped != null and tipped.stands_within():
		panel.position = Vector2i(tipped.tip_at(Vector2(panel.size), GAP).round())
		return
	var screen: Rect2 = owner_control.get_viewport().get_visible_rect().grow(-EDGE)
	var keep: Rect2 = subject(owner_control)
	var root: Node = owner_control.get_viewport()
	var tip_position: Vector2 = SlipPlacer.place(
		Vector2(panel.size), keep, GAP, screen, root, panel
	)
	panel.position = Vector2i(tip_position.round())


static func _is_tooltip(panel: Window) -> bool:
	return (
		panel is PopupPanel
		and (panel.theme_type_variation == VARIATION or panel.get_class() == "TooltipPanel")
	)


## Screen rect a tooltip on `control` must avoid: the control and its buttons (which may
## extend past its edge); for a SlipTip, its own `tip_keep()`.
static func subject(control: Control) -> Rect2:
	var tipped: SlipTip = control as SlipTip
	if tipped != null:
		return tipped.tip_keep()
	var rect: Rect2 = SlipPlacer.on_screen(control)
	for node: Node in control.find_children("*", "BaseButton", true, false):
		var button: Control = node as Control
		if button.is_visible_in_tree():
			rect = rect.merge(SlipPlacer.on_screen(button))
	return rect


func _on_added(node: Node) -> void:
	if node is PopupPanel and node.get_parent() is Control:
		settle.call_deferred(node as Window)
