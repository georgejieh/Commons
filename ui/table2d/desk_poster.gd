class_name DeskPoster
extends Control
## The table's poster pressed under the desk glass: its own paper inside the frame it was
## painted in, drawn to cover the glass about its middle and cut at the glass's edge. Corruption
## stages and dread layers reach it through `surface` (DreadLayers swaps its texture); dressing
## drawn on the poster is placed through on_poster() so it keeps its place on the paper.

## The poster as painted, which the dread layers and the stages swap.
var surface: TextureRect = TextureRect.new()
var _desk: DeskTop


func _init(desk: DeskTop) -> void:
	_desk = desk
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.texture = ArtStages.resolve(ScreenKit.ART.table_surface)
	surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	surface.stretch_mode = TextureRect.STRETCH_SCALE
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(surface)
	resized.connect(_cover)


# A poster sized before it entered the tree is not told of its size again.
func _ready() -> void:
	_cover()


## Screen pixels per pixel of the poster.
func zoom() -> float:
	var paper: Vector2 = _desk.poster_paper.size
	return maxf(size.x / paper.x, size.y / paper.y)


## Screen position of a point of the poster's painting.
func on_poster(point: Vector2) -> Vector2:
	var paper: Rect2 = _desk.poster_paper
	return global_position + size / 2.0 + (point - paper.get_center()) * zoom()


func _cover() -> void:
	var scale_factor: float = zoom()
	var painted: Vector2 = ScreenKit.ART.table_surface.get_size()
	surface.size = painted * scale_factor
	surface.position = size / 2.0 - _desk.poster_paper.get_center() * scale_factor
