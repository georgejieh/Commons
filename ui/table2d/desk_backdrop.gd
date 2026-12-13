class_name DeskBackdrop
extends Control
## The worn wooden desk, drawn as wide as the screen from the three pieces of its painting
## that show around the glass: the rack along its far edge, the wood right of the glass where
## the ledger and controls lie, and the near edge. The side's outer edge, mirrored, also fills
## the few pixels left of the glass. The rack hangs from the top and the near edge sits on the
## bottom; on a taller screen only the wood between them stretches.

var _desk: DeskTop
var _top: Texture2D
var _side: Texture2D
var _foot: Texture2D


func _init(desk: DeskTop) -> void:
	_desk = desk
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art: ArtLibrary = ScreenKit.ART
	_top = ArtStages.picture(art.desk_top)
	_side = ArtStages.picture(art.desk_side)
	_foot = ArtStages.picture(art.desk_foot)


## Screen pixels per pixel of the painting.
func zoom() -> float:
	return size.x / _desk.painting.x


## Screen y where the rack piece ends.
func top_foot() -> float:
	return (_desk.top_rows.y - _desk.top_rows.x) * zoom()


## Screen y where the near edge's piece starts.
func foot_top() -> float:
	return size.y - (_desk.foot_rows.y - _desk.foot_rows.x) * zoom()


func _draw() -> void:
	var scale_factor: float = zoom()
	draw_texture_rect(_top, Rect2(0.0, 0.0, size.x, top_foot()), false)
	var left: float = _desk.side.position.x * scale_factor
	draw_texture_rect(_side, Rect2(left, top_foot(), size.x - left, foot_top() - top_foot()), false)
	draw_texture_rect(_foot, Rect2(0.0, foot_top(), size.x, size.y - foot_top()), false)
	_draw_left_edge(size.x - left)


## Draws the few pixels of wood left of the glass, so its corner clips show whole: the side
## piece's outer edge, mirrored, so the desk's edge meets the screen's.
func _draw_left_edge(side_width: float) -> void:
	var sliver: float = _desk.glass.position.x
	if sliver <= 0.0:
		return
	var source: Vector2 = _side.get_size()
	var source_width: float = sliver * source.x / side_width
	draw_set_transform(Vector2(sliver, 0.0), 0.0, Vector2(-1.0, 1.0))
	var dest_rect: Rect2 = Rect2(0.0, top_foot(), sliver, foot_top() - top_foot())
	draw_texture_rect_region(
		_side, dest_rect, Rect2(source.x - source_width, 0.0, source_width, source.y)
	)
	draw_set_transform(Vector2.ZERO)
