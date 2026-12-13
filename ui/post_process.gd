class_name PostProcess
extends CanvasLayer
## Full-screen shader pass drawn above every screen. The quality setting turns it off, and
## the table's dread layers set its shader parameters.

## Shader the pass draws with.
const SHADER: Shader = preload("res://shaders/post_process.gdshader")
## Canvas layer of the pass, above the UI.
const LAYER: int = 100
## Quality setting key that turns the pass on and off.
const SETTING: String = "post_process"

var _rect: ColorRect = ColorRect.new()
var _material: ShaderMaterial = ShaderMaterial.new()


func _ready() -> void:
	layer = LAYER
	_material.shader = SHADER
	_rect.material = _material
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)
	Settings.changed.connect(_on_setting)
	_apply_quality()


## The pass's shader material.
func material() -> ShaderMaterial:
	return _material


## True while the pass is visible.
func is_on() -> bool:
	return _rect.visible


func _on_setting(key: String) -> void:
	if key == SETTING:
		_apply_quality()


func _apply_quality() -> void:
	_rect.visible = bool(Settings.value(SETTING))
