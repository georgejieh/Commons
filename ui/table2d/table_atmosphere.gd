class_name TableAtmosphere
extends Control
## The dark room around the table: near-black outside the lamp's pool of light, with faint
## eyes watching from beyond it. It sits above the table surface and below the cards, seats
## and controls. The dread layers drive its materials: the pool shrinks as Famine rises and
## more eyes show as Denunciation rises.

## Shader for the lamp's pool of light.
const LAMP_SHADER: Shader = preload("res://shaders/lamp_light.gdshader")
## Shader for the eyes watching from beyond the lamp.
const WATCHERS_SHADER: Shader = preload("res://shaders/watchers.gdshader")
## Settings for the lamp's 2D light, which lights the normal maps of the table and cards.
const LIGHT: TableLight = preload("res://data/ui/table_light.tres")

var _lamp: ColorRect = ColorRect.new()
var _watchers: TextureRect = ScreenKit.cover(ScreenKit.ART.watchers)
var _lamp_material: ShaderMaterial = ShaderMaterial.new()
var _eyes_material: ShaderMaterial = ShaderMaterial.new()
## The lamp as a 2D light for the normal-mapped table and cards.
var _light: PointLight2D = Lighting.light(LIGHT)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lamp_material.shader = LAMP_SHADER
	_lamp.material = _lamp_material
	_lamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lamp.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_lamp)
	_eyes_material.shader = WATCHERS_SHADER
	_watchers.material = _eyes_material
	add_child(_watchers)
	add_child(_light)
	resized.connect(_place_light)
	_place_light()


## Returns the lamp's 2D light, so the performance tool can measure the table without it.
func light() -> PointLight2D:
	return _light


## Returns the lamp's material, driven by the dread layers.
func lamp_material() -> ShaderMaterial:
	return _lamp_material


## Returns the watching eyes' material, driven by the dread layers.
func eyes_material() -> ShaderMaterial:
	return _eyes_material


func _place_light() -> void:
	_light.position = size * LIGHT.position
	_light.texture_scale = maxf(size.x, 1.0) * LIGHT.reach / Lighting.LIGHT_TEXTURE_SIZE
