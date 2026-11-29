class_name RoomColumn
extends Container
## The four rows of a page built as a room (ADR 0044), in order: what hangs at the top,
## what stands on the back shelf, the shelf's cubbyholes, and what stands on the counter.
## The top row hangs from the top, the last stands at the counter's near edge, the
## cubbyholes are over it and the second row's things stand on them, with no gap. Room to
## spare goes to the gaps first, then to the bare wall over the shelf. It needs its four
## rows, and lays nothing out before it has them.

## The room left for what stands on the shelf changed: what fits itself down fits into it.
signal shelf_room_changed(tall: float)

## How many rows a page has.
const ROWS: int = 4

var _shelf_room: float = -1.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_sort()


func _get_minimum_size() -> Vector2:
	var least: Vector2 = Vector2.ZERO
	for row: Control in _rows():
		var need: Vector2 = row.get_combined_minimum_size()
		least = Vector2(maxf(least.x, need.x), least.y + need.y)
	return least


## The room over the shelf for what stands on it, in pixels.
func shelf_room() -> float:
	return _shelf_room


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
	var tall: Array[float] = []
	for row: Control in rows:
		tall.append(row.get_combined_minimum_size().y)
	var foot: float = RoomBackdrop.counter(size).y - room.counter_foot
	var held: float = tall[0] + tall[2] + tall[3]
	var least: float = room.top_gap.x + room.header_gap.x + room.shelf_gap.x
	var most: float = room.top_gap.y + room.header_gap.y + room.shelf_gap.y
	var spare: float = foot - held - tall[1] - least
	var share: float = clampf(spare / maxf(most - least, 1.0), 0.0, 1.0)
	var top: float = lerpf(room.top_gap.x, room.top_gap.y, share)
	var shelf: float = foot - tall[3] - lerpf(room.shelf_gap.x, room.shelf_gap.y, share) - tall[2]
	var wall: float = RoomBackdrop.doorway(size).position.x - room.door_gap - room.side
	var along: float = RoomBackdrop.counter_end(size) - room.side
	var wide: float = size.x - room.side * 2.0
	fit_child_in_rect(rows[0], Rect2(room.side, top, wide, tall[0]))
	fit_child_in_rect(rows[1], Rect2(room.side, shelf - tall[1], wall, tall[1]))
	fit_child_in_rect(rows[2], Rect2(room.side, shelf, wall, tall[2]))
	fit_child_in_rect(rows[3], Rect2(room.side, foot - tall[3], along, tall[3]))
	_tell_room(foot - held - least)


## Says how much room what stands on the shelf may take, when that changed.
func _tell_room(tall: float) -> void:
	if is_equal_approx(tall, _shelf_room):
		return
	_shelf_room = tall
	shelf_room_changed.emit(tall)
