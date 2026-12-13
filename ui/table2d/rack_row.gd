class_name RackRow
extends Container
## Lays out the rack's items in a row from the left, centred on the rack's line, with equal
## gaps between the painted shapes (ArtSilhouette). When items do not fit, `gives` shrinks
## first, down to `gives_least`; only then do gaps narrow, never below LEAST.

## Narrowest gap between two items, in pixels.
const LEAST: int = 6

## Width available to the row, up to the Menu plate's paint, in pixels.
var room: float = 0.0:
	set(value):
		room = value
		queue_sort()
## Width reserved at the row's end for a control the row does not own, in pixels; 0 for none.
var tail: float = 0.0:
	set(value):
		tail = value
		queue_sort()
## Gap target while `gives` can still shrink, in pixels.
var widest: float = 18.0
## Y of the rack's line, from the row's top, in pixels.
var line: float = 0.0
## The item that shrinks first when the row runs out of room; null if only gaps narrow.
var gives: Control = null
## Width of `gives` when there is room.
var gives_full: float = 0.0
## Minimum width of `gives`.
var gives_least: float = 0.0
## The gap used in the last layout.
var gap: float = 18.0
## X where the reserved end space starts, from the row's left, in the last layout.
var tail_at: float = 0.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_lay()


func _lay() -> void:
	var things: Array[Control] = []
	var paint: Array[Rect2] = []
	var total_width: float = tail
	for child: Node in get_children():
		var thing: Control = child as Control
		if thing == null or not thing.visible:
			continue
		fit_child_in_rect(thing, Rect2(Vector2.ZERO, thing.get_combined_minimum_size()))
		var seen: Rect2 = ArtSilhouette.of(thing)
		things.append(thing)
		paint.append(seen)
		total_width += seen.size.x
	# One gap after each item (the last before the Menu plate), and one after the reserved space.
	var gaps: int = things.size() + (1 if tail > 0.0 else 0)
	if gaps == 0:
		return
	if _give(total_width + gaps * widest - room):
		# The new width triggers another layout.
		return
	var spare: float = maxf(room - total_width, LEAST * gaps)
	gap = maxf(floorf(spare / gaps), LEAST)
	# Leftover whole pixels go one each to the first gaps.
	var extra_pixels: int = floori(spare - gap * gaps)
	var x: float = 0.0
	for index: int in things.size():
		var seen: Rect2 = paint[index]
		things[index].position = Vector2(x - seen.position.x, line - seen.get_center().y)
		x += seen.size.x + gap + (1.0 if index < extra_pixels else 0.0)
	tail_at = x


## Shrinks `gives` by up to `shortfall` pixels, no further than `gives_least`, or restores
## its width when there is room. Returns true if its width changed.
func _give(shortfall: float) -> bool:
	if gives == null:
		return false
	var current_width: float = gives.custom_minimum_size.x
	var target_width: float = clampf(floorf(current_width - shortfall), gives_least, gives_full)
	if is_equal_approx(target_width, current_width):
		return false
	gives.custom_minimum_size.x = target_width
	return true
