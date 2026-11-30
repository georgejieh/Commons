class_name TitlePoster
extends Control
## The title's painted poster (ADR 0044), drawn to cover the screen about its middle, so a
## taller screen crops its sides and never stretches it. The banner the name is lettered
## on, the cloth that starts a run and the post the boards hang on are painted in it, blank,
## at the same place at every corruption stage; this says where a point of the painting
## comes to lie, for what is set on them.

## Where things are on the painting, and how the page is lettered.
const PAGE: TitlePage = preload("res://data/ui/title_page.tres")

## The painting at the stage the art shows, held while the page is.
var art: Texture2D


func _init() -> void:
	art = ArtStages.picture(ScreenKit.ART.title_poster)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## How many pixels of the screen a pixel of the painting takes.
func zoom() -> float:
	var extent: Vector2 = art.get_size()
	return maxf(size.x / extent.x, size.y / extent.y)


## Where the painting's top left corner lies: off the screen where it is cropped.
func corner() -> Vector2:
	return (size - art.get_size() * zoom()) / 2.0


## Where a point of the painting comes to lie.
func on_screen(point: Vector2) -> Vector2:
	return corner() + point * zoom()


## Where a box of the painting comes to lie.
func box_on_screen(box: Rect2) -> Rect2:
	return Rect2(on_screen(box.position), box.size * zoom())


## A line across the painting's cloth (Sag), where it comes to lie.
func line_on_screen(line: Vector3) -> Vector3:
	return Sag.on_screen(line, corner(), zoom())


func _draw() -> void:
	draw_texture_rect(art, Rect2(corner(), art.get_size() * zoom()), false)
