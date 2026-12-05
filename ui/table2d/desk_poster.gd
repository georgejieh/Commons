class_name DeskPoster
extends Control
## The table's poster pressed under the desk glass (ADR 0046): its own paper, inside the
## frame it was painted in, drawn to cover the glass about its middle and cut at the
## glass's edge. Every corruption stage and dread layer reaches it as before, through the
## poster's TextureRect (DreadLayers swaps its texture), and what the dressing draws on the
## poster is placed through on_poster(), so it keeps its place on the paper.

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


## The screen's pixels for each pixel of the poster.
func zoom() -> float:
	var paper: Vector2 = _desk.poster_paper.size
	return maxf(size.x / paper.x, size.y / paper.y)


## Where a point of the poster's painting lies on the screen.
func on_poster(point: Vector2) -> Vector2:
	var paper: Rect2 = _desk.poster_paper
	return global_position + size / 2.0 + (point - paper.get_center()) * zoom()


func _cover() -> void:
	var grown: float = zoom()
	var painted: Vector2 = ScreenKit.ART.table_surface.get_size()
	surface.size = painted * grown
	surface.position = size / 2.0 - _desk.poster_paper.get_center() * grown
