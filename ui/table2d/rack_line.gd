class_name RackLine
extends RefCounted
## The line along the desk's rack (ADR 0046) that every thing on it stands its middle on,
## and the plate Menu holds at its right end, which the arrival's Skip twins: at the table
## one gap left of Menu's keys, on a page with no rack in Menu's own place.


## The middle of the rack's painted face, down the screen: the line every thing on the
## rack, Menu and the arrival's Skip stand their middles on.
static func rail_line() -> float:
	var desk: DeskTop = TableDesk.DESK
	return (desk.rack_face.x + desk.rack_face.y) / 2.0 * TableDesk.STAGE.x / desk.painting.x


## The size of Menu's plate and of Skip's, its twin: as tall as a meter's plate, as wide
## as the wider of their words in font needs.
static func plate_size(font: Font) -> Vector2:
	var inset: Vector4 = RoomKit.ROOM.label_inset
	var px: int = TextSize.px(TableHud.MENU_SIZE)
	var widest: float = 0.0
	for key: String in ["pause.open", "tutorial.skip"]:
		var words: String = TranslationServer.translate(key)
		widest = maxf(widest, font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	var eyebrow: float = CommonsTheme.MEDIUM.get_height(
		TextSize.px(CommonsTheme.STYLE.eyebrow_size)
	)
	var tall: float = eyebrow + TableDesk.DESK.meter_bar.y + inset.y + inset.w
	return Vector2(ceilf(widest + inset.x + inset.z), ceilf(tall))


## Where Menu's plate stands at the table, on screen: on the rack's line, its right edge
## over the controls' labels. The arrival's Skip stands here on a page with no rack.
static func menu_plate(font: Font) -> Rect2:
	return RackLine.menu_corner(RackLine.plate_size(font))


## Where a plate as big as plate stands in Menu's place at the table, on screen.
static func menu_corner(plate: Vector2) -> Rect2:
	var at: Vector2 = Vector2(
		TableDesk.plates_right() - plate.x, RackLine.rail_line() - plate.y / 2.0
	)
	return Rect2(at, plate)
