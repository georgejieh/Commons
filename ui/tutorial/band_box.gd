class_name BandBox
extends StyleBox
## Another style drawn only in a band across the rect it is given, so a control as tall
## as its neighbour can show its own face level with that neighbour's: the arrival's Skip
## stands as tall as Menu at the table, its plate level with Menu's words (ADR 0026).

var _inner: StyleBox
var _band: Rect2


## inner drawn across band, a rect in the control's own pixels whose height is all that
## is drawn; the words are centred in the band.
func _init(inner: StyleBox, band: Rect2, words_tall: float) -> void:
	_inner = inner
	_band = band
	var spare: float = maxf((band.size.y - words_tall) / 2.0, 0.0)
	content_margin_left = inner.get_margin(SIDE_LEFT)
	content_margin_right = inner.get_margin(SIDE_RIGHT)
	content_margin_top = band.position.y + spare
	content_margin_bottom = spare


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var band: Rect2 = Rect2(
		rect.position.x, rect.position.y + _band.position.y, rect.size.x, _band.size.y
	)
	_inner.draw(to_canvas_item, band)
