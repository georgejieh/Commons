class_name ReadingLight
extends Node
## Keeps the words the player must read at the table over their contrast floor (ADR 0035):
## each frame it tells the full-screen pass where their papers lie, and there the pass lets
## the stage's and the horrors' dark down no lower than its reading light, and the grain
## and misregistration no further than on a clean board (post_process.gdshader). The look
## at stage 0 is the same: no paper stands that dark there. Leaving the table, none.

## The most papers the pass holds: its reading array is this long.
const MOST: int = 16
## The pass's floor for the light on a reading paper, from 0 (black) to 1.
const FLOOR: float = 0.6
## The most grain on a reading paper: a clean board's.
const GRAIN: float = 0.035
## The most misregistration on a reading paper, in pixels: a clean board's.
const MISREGISTRATION: float = 1.2

## The papers, each a Control: a thing's label plate for a PropButton, else its own box.
var papers: Array[Control] = []
var _material: ShaderMaterial = null
var _written: PackedVector4Array = PackedVector4Array()


func _init(material: ShaderMaterial) -> void:
	_material = material
	_material.set_shader_parameter("reading_light", FLOOR)
	_material.set_shader_parameter("reading_grain", GRAIN)
	_material.set_shader_parameter("reading_misregistration", MISREGISTRATION)


func _process(_delta: float) -> void:
	var shown: PackedVector4Array = rects()
	if shown == _written:
		return
	_written = shown
	var full: PackedVector4Array = shown.duplicate()
	full.resize(MOST)
	_material.set_shader_parameter("reading", full)
	_material.set_shader_parameter("reading_count", shown.size())


func _exit_tree() -> void:
	_material.set_shader_parameter("reading_count", 0)
	_written = PackedVector4Array()


## Each shown paper's place on screen in UV, as the pass reads it.
func rects() -> PackedVector4Array:
	var made: PackedVector4Array = PackedVector4Array()
	var screen: Vector2 = get_viewport().get_visible_rect().size
	for paper: Control in papers:
		if made.size() == MOST or not paper.is_visible_in_tree():
			continue
		var box: Rect2 = ReadingLight.paper_rect(paper)
		var from: Vector2 = box.position / screen
		var to: Vector2 = box.end / screen
		made.append(Vector4(from.x, from.y, to.x, to.y))
	return made


## A paper's box on screen: a thing's label plate, else the control's own box.
static func paper_rect(paper: Control) -> Rect2:
	var thing: PropButton = paper as PropButton
	if thing != null:
		return paper.get_global_transform() * thing.plate_rect()
	return paper.get_global_rect()
