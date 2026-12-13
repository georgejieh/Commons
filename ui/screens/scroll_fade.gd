class_name ScrollFade
extends Control
## Paper-coloured fade over the top and bottom edges of a ScrollContainer while more content
## lies past that edge. It ignores input, is a top-level node and follows the scroll's
## on-screen rect each frame.

## Maximum band height in pixels; a band is never taller than a third of the scroll.
const BAND: float = 64.0
## Alpha of a band's solid side, at the scroll's edge.
const DEPTH: float = 0.94
## The scroll counts as at an end within this many pixels.
const SLACK: float = 1.0

var _scroll: ScrollContainer
var _paper: Color
## The rect and bands last drawn; a redraw happens only when one changes.
var _drawn: Rect2 = Rect2()
var _bands: Vector2i = Vector2i(-1, -1)


## Adds a fade over `scroll`, coloured `paper`.
static func over(scroll: ScrollContainer, paper: Color = ScreenKit.PAPER) -> ScrollFade:
	var fade: ScrollFade = ScrollFade.new()
	fade._scroll = scroll
	fade._paper = paper
	fade.name = "ScrollFade"
	fade.top_level = true
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.focus_mode = Control.FOCUS_NONE
	scroll.add_child(fade)
	return fade


## True while content remains below the visible part of the scroll.
func more_below() -> bool:
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	return bar.max_value - bar.page - _scroll.scroll_vertical > SLACK


func _more_above() -> bool:
	return _scroll.scroll_vertical > SLACK


func _process(_delta: float) -> void:
	if _scroll == null or not is_instance_valid(_scroll):
		return
	var rect: Rect2 = _scroll.get_global_rect()
	var bands: Vector2i = Vector2i(int(_more_above()), int(more_below()))
	if rect == _drawn and bands == _bands:
		return
	_drawn = rect
	_bands = bands
	global_position = rect.position
	size = rect.size
	queue_redraw()


func _draw() -> void:
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	# Bands stop short of the scrollbar so it stays visible.
	var band_width: float = size.x - (bar.size.x if bar.visible else 0.0)
	var band_height: float = minf(BAND, size.y / 3.0)
	if _bands.x == 1:
		_band(Vector2(0.0, 0.0), band_width, band_height, true)
	if _bands.y == 1:
		_band(Vector2(0.0, size.y - band_height), band_width, band_height, false)


func _band(origin: Vector2, band_width: float, band_height: float, solid_top: bool) -> void:
	var clear: Color = Color(_paper, 0.0)
	var solid: Color = Color(_paper, DEPTH)
	var top_color: Color = solid if solid_top else clear
	var bottom_color: Color = clear if solid_top else solid
	var points: PackedVector2Array = [
		origin,
		origin + Vector2(band_width, 0.0),
		origin + Vector2(band_width, band_height),
		origin + Vector2(0.0, band_height)
	]
	draw_polygon(points, [top_color, top_color, bottom_color, bottom_color])
