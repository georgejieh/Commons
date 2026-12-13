class_name EnvelopeFigure
extends Control
## The envelope drawn by EnvelopePaper at its current size, opened by `opened`.

## How the envelope is wrapped; decides how it is drawn and opens.
var wrapping: EnvelopeDef.Wrapping = EnvelopeDef.Wrapping.STRING_TIE
## Index of the envelope, so each keeps its own stains.
var which: int = 0
## How far open the envelope is, from 0 shut to 1 open; setting it redraws.
var opened: float = 0.0:
	set(value):
		opened = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	EnvelopePaper.draw(self, Rect2(Vector2.ZERO, size), wrapping, BowlGrime.wear(), which, opened)
