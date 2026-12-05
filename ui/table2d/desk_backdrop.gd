class_name DeskBackdrop
extends Control
## The worn wooden desk the table is (ADR 0046), drawn as wide as the screen from the
## three pieces of its painting that show round the glass: the rack along its far edge,
## the wood right of the glass where the ledger and the controls lie, and the near edge.
## The rest of the painting lies under the poster and was never kept. The rack hangs from
## the top and the near edge stands on the bottom; on a taller screen the wood between
## them is all that stretches, so the desk shows more wood and nothing moves apart.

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


## The screen's pixels for each pixel of the painting.
func zoom() -> float:
	return size.x / _desk.painting.x


## Where the rack piece ends, down the screen.
func top_foot() -> float:
	return (_desk.top_rows.y - _desk.top_rows.x) * zoom()


## Where the near edge's piece starts, down the screen.
func foot_top() -> float:
	return size.y - (_desk.foot_rows.y - _desk.foot_rows.x) * zoom()


func _draw() -> void:
	var grown: float = zoom()
	draw_texture_rect(_top, Rect2(0.0, 0.0, size.x, top_foot()), false)
	var left: float = _desk.side.position.x * grown
	draw_texture_rect(_side, Rect2(left, top_foot(), size.x - left, foot_top() - top_foot()), false)
	draw_texture_rect(_foot, Rect2(0.0, foot_top(), size.x, size.y - foot_top()), false)
