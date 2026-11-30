class_name RoomBackdrop
extends Control
## The painted room behind a page (ADR 0044), drawn as wide as the screen: its mural hangs
## from the top, its counter stands on the bottom, and the plain wall between them is all
## that stretches, so a taller screen has more wall and never more counter. Says where the
## counter and the doorway come to lie, for what stands in them.

var _art: Texture2D
var _tint: Color


func _init(painting: Texture2D, tint: Color = Color.WHITE) -> void:
	_art = ArtStages.resolve(painting)
	_tint = tint
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Where a point of the painting comes to lie on a screen.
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


## The doorway on a screen: its frame's outer left, the screen's right edge, its head and
## its sill.
static func doorway(screen: Vector2) -> Rect2:
	var extent: Vector2 = ScreenKit.ART.store.get_size()
	var door: Rect2 = RoomKit.ROOM.doorway
	var made: Rect2 = Rect2(on_screen(door.position, screen, extent), Vector2.ZERO)
	made.end = on_screen(door.end, screen, extent)
	return made


## Where the counter's top meets the wall (x) and where its near edge is (y), down a screen.
static func counter(screen: Vector2) -> Vector2:
	var extent: Vector2 = ScreenKit.ART.store.get_size()
	var room: StoreRoom = RoomKit.ROOM
	return Vector2(
		on_screen(Vector2(0.0, room.counter_back), screen, extent).y,
		on_screen(Vector2(0.0, room.counter_front), screen, extent).y
	)


## Where the counter ends across a screen, at its near edge.
static func counter_end(screen: Vector2) -> float:
	var extent: Vector2 = ScreenKit.ART.store.get_size()
	return on_screen(Vector2(RoomKit.ROOM.counter_end, 0.0), screen, extent).x


func _draw() -> void:
	var room: StoreRoom = RoomKit.ROOM
	var extent: Vector2 = _art.get_size()
	var edges: Array[float] = [0.0, room.mural_foot, room.wall_foot, extent.y]
	for band: int in 3:
		var source: Rect2 = Rect2(0.0, edges[band], extent.x, edges[band + 1] - edges[band])
		var top: float = on_screen(source.position, size, extent).y
		var foot: float = on_screen(source.end, size, extent).y
		draw_texture_rect_region(_art, Rect2(0.0, top, size.x, foot - top), source, _tint)
