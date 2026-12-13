class_name RoomColumn
extends Container
## Lays out the four rows of a room page, top to bottom: hanging items, back-shelf props,
## shelf cubbyholes and counter items. Spare height goes first to the cubbyholes and gaps,
## then to bare wall above the shelf. Does nothing until it has exactly four rows.

## Emitted when the height available for shelf props changes.
signal shelf_room_changed(tall: float)
## Emitted before each layout with the maximum width of the counter row, from the room's
## side to the doorway jamb.
signal counter_room(wide: float)

## Number of rows a page has.
const ROWS: int = 4

var _shelf_room: float = -1.0
## Height the cubbyholes could use; they do not grow past it.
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


## Sets the height the cubbyholes may grow to when there is spare room.
func want_holes(height: float) -> void:
	if not is_equal_approx(height, _holes_wanted):
		_holes_wanted = height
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
	# The counter row ends at the doorway jamb; the counter continues under the door.
	var counter_width: float = RoomBackdrop.doorway(size).position.x - room.side
	counter_room.emit(counter_width)
	var heights: Array[float] = []
	for row: Control in rows:
		heights.append(row.get_combined_minimum_size().y)
	var foot: float = RoomBackdrop.counter(size).y - room.counter_foot
	var fixed_height: float = heights[0] + heights[2] + heights[3]
	var least: float = room.top_gap + room.header_gap.x + room.shelf_gap.x
	var loose: float = room.top_gap + room.header_gap.y + room.shelf_gap.y
	var spare: float = maxf(foot - fixed_height - heights[1] - least, 0.0)
	# Spare height goes to the cubbyholes up to their usual height, then the gaps, then the
	# cubbyholes up to their maximum; any remainder is bare wall.
	var first: float = clampf(room.shelf_height.x - heights[2], 0.0, spare)
	spare -= first
	var share: float = clampf(spare / maxf(loose - least, 1.0), 0.0, 1.0)
	spare -= share * (loose - least)
	var holes: float = heights[2] + first
	var most: float = minf(room.shelf_height.y, _holes_wanted)
	holes += clampf(most - holes, 0.0, spare)
	var shelf: float = foot - heights[3] - lerpf(room.shelf_gap.x, room.shelf_gap.y, share) - holes
	var wall: float = RoomBackdrop.doorway(size).position.x - room.door_gap - room.side
	var content_width: float = size.x - room.side * 2.0
	fit_child_in_rect(rows[0], Rect2(room.side, room.top_gap, content_width, heights[0]))
	fit_child_in_rect(rows[1], Rect2(room.side, shelf - heights[1], wall, heights[1]))
	fit_child_in_rect(rows[2], Rect2(room.side, shelf, wall, holes))
	fit_child_in_rect(rows[3], Rect2(room.side, foot - heights[3], counter_width, heights[3]))
	_tell_room(foot - fixed_height - least)


## Emits shelf_room_changed when the shelf height changed.
func _tell_room(height: float) -> void:
	if is_equal_approx(height, _shelf_room):
		return
	_shelf_room = height
	shelf_room_changed.emit(height)
