class_name RackRow
extends Container
## The rack's things in a row from its left end (ADR 0046), each with the middle of its
## paint on the rack's line and one gap between the paint of neighbours (ArtSilhouette),
## not between their controls. The row keeps to the room it is given, left of the corner
## Menu holds: when its things grow at a larger text size, or the corner takes a quiet
## control too, the thing that gives way gives width first, down to its least; only then
## do the gaps narrow, never below LEAST, so nothing is pushed off the rack or under Menu.

## The narrowest gap between two things, in pixels.
const LEAST: int = 6

## How wide the row may be, in pixels.
var room: float = 0.0:
	set(value):
		room = value
		queue_sort()
## The gap between things when there is room for it, in pixels.
var widest: float = 18.0
## Where the rack's line runs, down from the row's top, in pixels.
var line: float = 0.0
## The thing that gives width first when the row runs out of room; none for a row that
## only narrows its gaps.
var gives: Control = null
## That thing's width when there is room.
var gives_full: float = 0.0
## The least width that thing gives way to.
var gives_least: float = 0.0
## The gap the row last laid its things with.
var gap: float = 18.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_lay()


func _lay() -> void:
	var things: Array[Control] = []
	var paint: Array[Rect2] = []
	var wide: float = 0.0
	for child: Node in get_children():
		var thing: Control = child as Control
		if thing == null or not thing.visible:
			continue
		fit_child_in_rect(thing, Rect2(Vector2.ZERO, thing.get_combined_minimum_size()))
		var seen: Rect2 = ArtSilhouette.of(thing)
		things.append(thing)
		paint.append(seen)
		wide += seen.size.x
	var gaps: float = maxf(things.size() - 1, 0)
	if _give(wide + gaps * widest - room):
		# The thing's new width lays the row again.
		return
	gap = widest
	if gaps > 0.0:
		gap = clampf(floorf((room - wide) / gaps), LEAST, widest)
	var x: float = 0.0
	for index: int in things.size():
		var seen: Rect2 = paint[index]
		things[index].position = Vector2(x - seen.position.x, line - seen.get_center().y)
		x += seen.size.x + gap


## Gives width from the thing that gives way, as much as over asks and as far as its
## least, or takes it back while there is room; true when its width changed.
func _give(over: float) -> bool:
	if gives == null:
		return false
	var now: float = gives.custom_minimum_size.x
	var wanted: float = clampf(floorf(now - over), gives_least, gives_full)
	if is_equal_approx(wanted, now):
		return false
	gives.custom_minimum_size.x = wanted
	return true
