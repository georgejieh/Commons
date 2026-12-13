class_name TitlePoster
extends Control
## The title's painted poster, drawn to cover the screen around its centre (cropped, never
## stretched). It holds the banner, cloth and post at fixed places in every corruption stage;
## the methods convert painting coordinates to screen coordinates.

## Positions of things on the painting and the page's lettering.
const PAGE: TitlePage = preload("res://data/ui/title_page.tres")

## The painting at the current corruption stage, held while the page is open.
var art: Texture2D


func _init() -> void:
	art = ArtStages.picture(ScreenKit.ART.title_poster)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Screen pixels per painting pixel.
func zoom() -> float:
	var extent: Vector2 = art.get_size()
	return maxf(size.x / extent.x, size.y / extent.y)


## Screen position of the painting's top-left corner; off screen where it is cropped.
func corner() -> Vector2:
	return (size - art.get_size() * zoom()) / 2.0


## Screen position of `point` on the painting.
func on_screen(point: Vector2) -> Vector2:
	return corner() + point * zoom()


## Screen rect of `box` on the painting.
func box_on_screen(box: Rect2) -> Rect2:
	return Rect2(on_screen(box.position), box.size * zoom())


## Screen position of `line`, a line across the painting's cloth (see Sag).
func line_on_screen(line: Vector3) -> Vector3:
	return Sag.on_screen(line, corner(), zoom())


func _draw() -> void:
	draw_texture_rect(art, Rect2(corner(), art.get_size() * zoom()), false)
