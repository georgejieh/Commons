class_name RackLine
extends RefCounted
## The line along the desk's rack (ADR 0046) that every thing on it stands its middle on,
## the plate Menu holds at the rack's right end, as far inside the painted shelf's end as
## the rack's first thing stands inside its other end, and the plate the arrival's Skip
## twins it with: at the table in the rack's row before Menu's keys, and on a page with no
## rack in the screen's top right corner, over the controls' labels.

## A plate's painting, to find where its paint lies in a box.
static var _plate: RoomBox = null


## The middle of the rack's painted face, down the screen: the line every thing on the
## rack, Menu and the arrival's Skip stand their middles on.
static func rail_line() -> float:
	var desk: DeskTop = TableDesk.DESK
	return (desk.rack_face.x + desk.rack_face.y) / 2.0 * TableDesk.STAGE.x / desk.painting.x


## Where the painted shelf's face starts and ends across the screen at the rack's line.
static func shelf_ends() -> Vector2:
	var desk: DeskTop = TableDesk.DESK
	return desk.shelf_face * TableDesk.STAGE.x / desk.painting.x


## Where Menu's plate's paint ends across the screen: as far inside the shelf's right end
## as the rack's first thing starts inside its left end.
static func menu_end() -> float:
	var shelf: Vector2 = RackLine.shelf_ends()
	return shelf.y - (TableDesk.DESK.rack.position.x - shelf.x)


## The size of Menu's plate and of Skip's, its twin: as tall as a meter's plate, as wide
## as the wider of their words in font needs.
static func plate_size(font: Font) -> Vector2:
	var inset: Vector4 = RoomKit.ROOM.label_inset
	var px: int = TextSize.px(TableHud.MENU_SIZE)
	var widest: float = 0.0
	for key: String in ["pause.open", "tutorial.skip"]:
		var words: String = TranslationServer.translate(key)
		widest = maxf(widest, font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	return Vector2(ceilf(widest + inset.x + inset.z), ceilf(RackGauge.meter_tall()))


## Where Menu's plate stands at the table, on screen: on the rack's line, its paint ending
## at menu_end().
static func menu_plate(font: Font) -> Rect2:
	var size: Vector2 = RackLine.plate_size(font)
	var box: Rect2 = Rect2(Vector2(0.0, RackLine.rail_line() - size.y / 2.0), size)
	box.position.x = RackLine.menu_end() - RackLine.plate_paint(box).end.x
	return box


## Where a plate as big as plate stands on a page with no rack, on screen: on the rack's
## line, its right edge over the right edge of the controls' labels at the table. The
## arrival's Skip stands here, where it stood while Menu did too (until fix 22).
static func page_corner(plate: Vector2) -> Rect2:
	var at: Vector2 = Vector2(
		TableDesk.plates_right() - plate.x, RackLine.rail_line() - plate.y / 2.0
	)
	return Rect2(at, plate)


## The paint of a plate drawn over box.
static func plate_paint(box: Rect2) -> Rect2:
	if _plate == null:
		_plate = RoomBox.new(RoomParts.LABEL, RoomShadow.Kind.NONE)
	return _plate.painted_rect(box)
