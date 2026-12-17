class_name RackLine
extends RefCounted
## Layout positions along the desk's rack: the line the rack's items are centred on, the
## Menu plate at the right end, and the matching Skip plate (before Menu's keys in the arrival,
## or top right on a page with no rack).

## Plate painting, used to find where its paint lies in a box.
static var _plate: RoomBox = null


## Vertical centre of the rack's painted face, in screen y: the line the rack's items, Menu
## and Skip are centred on.
static func rail_line() -> float:
	var desk: DeskTop = TableDesk.DESK
	return (desk.rack_face.x + desk.rack_face.y) / 2.0 * TableDesk.STAGE.x / desk.painting.x


## Screen x range (start, end) of the painted shelf's face at the rack's line.
static func shelf_ends() -> Vector2:
	var desk: DeskTop = TableDesk.DESK
	return desk.shelf_face * TableDesk.STAGE.x / desk.painting.x


## Screen x where the Menu plate's paint ends: as far inside the shelf's right end as the
## rack's first item is inside its left end.
static func menu_end() -> float:
	var shelf: Vector2 = RackLine.shelf_ends()
	return shelf.y - (TableDesk.DESK.rack.position.x - shelf.x)


## Size of the Menu plate and the matching Skip plate: as tall as a meter's plate, as wide
## as the wider of their texts in `font` needs.
static func plate_size(font: Font) -> Vector2:
	var inset: Vector4 = RoomKit.ROOM.label_inset
	var px: int = TextSize.px(TableHud.MENU_SIZE)
	var widest: float = 0.0
	for key: String in ["pause.open", "tutorial.skip"]:
		var words: String = TranslationServer.translate(key)
		widest = maxf(widest, font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	return Vector2(ceilf(widest + inset.x + inset.z), ceilf(RackGauge.meter_tall()))


## Screen rect of the Menu plate at the table: on the rack's line, its paint ending at
## menu_end().
static func menu_plate(font: Font) -> Rect2:
	var size: Vector2 = RackLine.plate_size(font)
	var box: Rect2 = Rect2(Vector2(0.0, RackLine.rail_line() - size.y / 2.0), size)
	box.position.x = RackLine.menu_end() - RackLine.plate_paint(box).end.x
	return box


## Screen x where the paint of Menu's keys starts, with Menu's words in `font`: the keys
## hang left of Menu's plate, as tall as `DeskTop.keys_tall`.
static func keys_left(font: Font) -> float:
	var rest: Texture2D = RoomKit.art(RoomParts.KEYS)
	var swung: Texture2D = RoomKit.art(RoomParts.KEYS_SWUNG)
	var scale: float = TableDesk.DESK.keys_tall / maxf(rest.get_height(), swung.get_height())
	var keys_x: float = (
		RackLine.menu_plate(font).position.x - rest.get_width() * scale - RoomKit.ROOM.label_gap
	)
	return keys_x + ArtSilhouette.used(rest).position.x * scale


## Screen rect of the arrival's Skip plate of size `extent`, on the rack's line with its paint
## ending `rack_gap` before the paint of Menu's keys, whatever the rack holds. The pages before
## the table and the table during the arrival both put it here, so it stays put as the table
## opens. `font` is Menu's.
static func arrival_skip(extent: Vector2, font: Font) -> Rect2:
	var box: Rect2 = Rect2(Vector2(0.0, RackLine.rail_line() - extent.y / 2.0), extent)
	var paint_end: float = RackLine.plate_paint(box).end.x
	box.position.x = RackLine.keys_left(font) - TableDesk.DESK.rack_gap - paint_end
	return box


## Screen rect of a plate of size `plate_extent` on a page with no rack: on the rack's line,
## its right edge at the right edge of the controls' labels at the table.
static func page_corner(plate_extent: Vector2) -> Rect2:
	var plate_position: Vector2 = Vector2(
		TableDesk.plates_right() - plate_extent.x, RackLine.rail_line() - plate_extent.y / 2.0
	)
	return Rect2(plate_position, plate_extent)


## The rect of the plate paint when drawn over `box`.
static func plate_paint(box: Rect2) -> Rect2:
	if _plate == null:
		_plate = RoomBox.new(RoomParts.LABEL, RoomShadow.Kind.NONE)
	return _plate.painted_rect(box)
