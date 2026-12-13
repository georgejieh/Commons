class_name RoomBackdrop
extends Control
## Painted room background drawn at screen width: the mural stays at the top and the counter
## at the bottom while only the plain wall between stretches. Also reports where the
## counter and doorway fall on screen.

var _art: Texture2D
var _tint: Color


func _init(painting: Texture2D, tint: Color = Color.WHITE) -> void:
	_art = ArtStages.resolve(painting)
	_tint = tint
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Screen position of `point` in the painting, for a `screen` size and `painting` size.
static func on_screen(point: Vector2, screen: Vector2, painting: Vector2) -> Vector2:
	var room: StoreRoom = RoomKit.ROOM
	var zoom: float = screen.x / painting.x
	var mural: float = room.mural_foot * zoom
	var wall: float = screen.y - (painting.y - room.wall_foot) * zoom
	var y: float = point.y * zoom
	if point.y >= room.wall_foot:
		y = screen.y - (painting.y - point.y) * zoom
	elif point.y > room.mural_foot:
		y = remap(point.y, room.mural_foot, room.wall_foot, mural, wall)
	return Vector2(point.x * zoom, y)


## The doorway's rectangle on a `screen`: from its frame's outer left to the screen's right
## edge, and from its head to its sill.
static func doorway(screen: Vector2) -> Rect2:
	var extent: Vector2 = ScreenKit.ART.store.get_size()
	var door: Rect2 = RoomKit.ROOM.doorway
	var rect: Rect2 = Rect2(on_screen(door.position, screen, extent), Vector2.ZERO)
	rect.end = on_screen(door.end, screen, extent)
	return rect


## Screen y positions of the counter's back edge, where it meets the wall (x), and its front
## edge (y), for a `screen` size.
static func counter(screen: Vector2) -> Vector2:
	var extent: Vector2 = ScreenKit.ART.store.get_size()
	var room: StoreRoom = RoomKit.ROOM
	return Vector2(
		on_screen(Vector2(0.0, room.counter_back), screen, extent).y,
		on_screen(Vector2(0.0, room.counter_front), screen, extent).y
	)


func _draw() -> void:
	var room: StoreRoom = RoomKit.ROOM
	var extent: Vector2 = _art.get_size()
	var edges: Array[float] = [0.0, room.mural_foot, room.wall_foot, extent.y]
	for band: int in 3:
		var source: Rect2 = Rect2(0.0, edges[band], extent.x, edges[band + 1] - edges[band])
		var top: float = on_screen(source.position, size, extent).y
		var foot: float = on_screen(source.end, size, extent).y
		draw_texture_rect_region(_art, Rect2(0.0, top, size.x, foot - top), source, _tint)
