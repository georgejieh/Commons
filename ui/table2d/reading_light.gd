class_name ReadingLight
extends Node
## Keeps text the player must read above a contrast floor. Each frame it tells the
## full-screen post-process pass where the reading papers are, and there the pass limits
## darkening to its reading light and grain and misregistration to a clean board's levels
## (post_process.gdshader). Nothing is limited at corruption stage 0.

## Maximum number of papers the pass holds (its array length).
const MOST: int = 16
## Minimum light on a reading paper, from 0 (black) to 1.
const FLOOR: float = 0.6
## Maximum grain on a reading paper: a clean board's.
const GRAIN: float = 0.035
## Maximum misregistration on a reading paper, in pixels: a clean board's.
const MISREGISTRATION: float = 1.2

## The papers: a PropButton's label plate, else the control's own box.
var papers: Array[Control] = []
var _material: ShaderMaterial = null
var _written: PackedVector4Array = PackedVector4Array()


func _init(material: ShaderMaterial) -> void:
	_material = material
	_material.set_shader_parameter("reading_light", FLOOR)
	_material.set_shader_parameter("reading_grain", GRAIN)
	_material.set_shader_parameter("reading_misregistration", MISREGISTRATION)


func _process(_delta: float) -> void:
	var current: PackedVector4Array = rects()
	if current == _written:
		return
	_written = current
	var full: PackedVector4Array = current.duplicate()
	full.resize(MOST)
	_material.set_shader_parameter("reading", full)
	_material.set_shader_parameter("reading_count", current.size())


func _exit_tree() -> void:
	_material.set_shader_parameter("reading_count", 0)
	_written = PackedVector4Array()


## Each visible paper's rect in screen UV (left, top, right, bottom), as the pass reads it.
func rects() -> PackedVector4Array:
	var uv_rects: PackedVector4Array = PackedVector4Array()
	var screen: Vector2 = get_viewport().get_visible_rect().size
	for paper: Control in papers:
		if uv_rects.size() == MOST or not paper.is_visible_in_tree():
			continue
		var box: Rect2 = ReadingLight.paper_rect(paper)
		var top_left: Vector2 = box.position / screen
		var bottom_right: Vector2 = box.end / screen
		uv_rects.append(Vector4(top_left.x, top_left.y, bottom_right.x, bottom_right.y))
	return uv_rects


## Screen rect of `paper`: a PropButton's label plate, else the control's own rect.
static func paper_rect(paper: Control) -> Rect2:
	var thing: PropButton = paper as PropButton
	if thing != null:
		return paper.get_global_transform() * thing.plate_rect()
	return paper.get_global_rect()
