class_name RoomColumn
extends Container
## The four rows of a page built as a room (ADR 0044), in order: what hangs at the top,
## what stands on the back shelf, the shelf's cubbyholes, and what stands on the counter.
## The top row hangs from the top, the last stands at the counter's near edge, the
## cubbyholes are over it and the second row's things stand on them, with no gap. Room to
## spare goes to the cubbyholes and the gaps first, then to the bare wall over the shelf.
## It needs its four rows, and lays nothing out before it has them.

## The room left for what stands on the shelf changed: what fits itself down fits into it.
signal shelf_room_changed(tall: float)
## How wide the counter's row may be, told before every layout: from the room's side to
## the doorway's jamb. What stands on the counter fits itself into it.
signal counter_room(wide: float)

## How many rows a page has.
const ROWS: int = 4

var _shelf_room: float = -1.0
## The height the cubbyholes could use, which they do not grow past.
var _holes_wanted: float = 0.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_sort()


func _get_minimum_size() -> Vector2:
	var least: Vector2 = Vector2.ZERO
	for row: Control in _rows():
		var need: Vector2 = row.get_combined_minimum_size()
		least = Vector2(maxf(least.x, need.x), least.y + need.y)
	return least


## Lets the cubbyholes grow, with room to spare, as far as a height they could use.
func want_holes(tall: float) -> void:
	if not is_equal_approx(tall, _holes_wanted):
		_holes_wanted = tall
		queue_sort()


func _rows() -> Array[Control]:
	var rows: Array[Control] = []
	for child: Node in get_children():
		if child is Control:
			rows.append(child as Control)
	return rows


func _sort() -> void:
	var rows: Array[Control] = _rows()
	if rows.size() != ROWS:
		return
	var room: StoreRoom = RoomKit.ROOM
	# What stands on the counter ends at the doorway's jamb; the counter runs on under it.
	var along: float = RoomBackdrop.doorway(size).position.x - room.side
	counter_room.emit(along)
	var tall: Array[float] = []
	for row: Control in rows:
		tall.append(row.get_combined_minimum_size().y)
	var foot: float = RoomBackdrop.counter(size).y - room.counter_foot
	var held: float = tall[0] + tall[2] + tall[3]
	var least: float = room.top_gap + room.header_gap.x + room.shelf_gap.x
	var loose: float = room.top_gap + room.header_gap.y + room.shelf_gap.y
	var spare: float = maxf(foot - held - tall[1] - least, 0.0)
	# The cubbyholes first, as far as their usual height; then the gaps; then the
	# cubbyholes as tall as they go; what is over is bare wall.
	var first: float = clampf(room.shelf_height.x - tall[2], 0.0, spare)
	spare -= first
	var share: float = clampf(spare / maxf(loose - least, 1.0), 0.0, 1.0)
	spare -= share * (loose - least)
	var holes: float = tall[2] + first
	var most: float = minf(room.shelf_height.y, _holes_wanted)
	holes += clampf(most - holes, 0.0, spare)
	var shelf: float = foot - tall[3] - lerpf(room.shelf_gap.x, room.shelf_gap.y, share) - holes
	var wall: float = RoomBackdrop.doorway(size).position.x - room.door_gap - room.side
	var wide: float = size.x - room.side * 2.0
	fit_child_in_rect(rows[0], Rect2(room.side, room.top_gap, wide, tall[0]))
	fit_child_in_rect(rows[1], Rect2(room.side, shelf - tall[1], wall, tall[1]))
	fit_child_in_rect(rows[2], Rect2(room.side, shelf, wall, holes))
	fit_child_in_rect(rows[3], Rect2(room.side, foot - tall[3], along, tall[3]))
	_tell_room(foot - held - least)


## Says how much room what stands on the shelf may take, when that changed.
func _tell_room(tall: float) -> void:
	if is_equal_approx(tall, _shelf_room):
		return
	_shelf_room = tall
	shelf_room_changed.emit(tall)
