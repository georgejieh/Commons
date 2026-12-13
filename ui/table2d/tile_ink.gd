class_name TileInk
extends RefCounted
## Draws the marks on the Sort tile over its painted faces: four suit pips on the banded
## face, and on the plain face the letters of the current sort (rank or groups). The letters
## are part of the tile's picture, so they scale with the tile rather than with text size.

## Height of the letters as a share of the tile's height.
const LETTERS: float = 0.42
## Height of a pip as a share of the tile's height.
const PIP: float = 0.3


## The letters for the plain face for `mode`, or an empty string when the banded face shows.
static func face_letters(mode: HandView.Sort) -> String:
	match mode:
		HandView.Sort.RANK:
			return TranslationServer.translate("sort.tile.rank")
		HandView.Sort.GROUPS:
			return TranslationServer.translate("sort.tile.groups")
	return ""


## Draws the marks for `face` (the tile's picture, drawn in `box`) on `canvas_item`: pips on
## the banded face, else `letters`, or `letters_before` when `use_letters_before` is set.
static func draw(
	canvas_item: RID,
	box: Rect2,
	face: Texture2D,
	use_letters_before: bool,
	letters: String,
	letters_before: String
) -> void:
	var centre: Vector2 = box.get_center()
	if face == RoomKit.art(RoomParts.TILE_TURNED):
		_pips(canvas_item, centre, box.size.y * PIP)
		return
	var font: Font = ScreenKit.DISPLAY_BOLD
	var px: int = roundi(box.size.y * LETTERS)
	var foot: float = centre.y + (font.get_ascent(px) - font.get_descent(px)) / 2.0
	var at: Vector2 = Vector2(box.position.x, foot)
	var ink: Color = Color(ScreenKit.INK, 0.85)
	var shown: String = letters_before if use_letters_before else letters
	font.draw_string(canvas_item, at, shown, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, px, ink)


# All four suits in a row across the band, in the same paper colour.
static func _pips(canvas_item: RID, centre: Vector2, pip_height: float) -> void:
	var ink: Color = ScreenKit.STYLE.paper_bright
	var step: float = pip_height * 1.35
	for index: int in 4:
		var at: Vector2 = centre + Vector2((float(index) - 1.5) * step, 0.0)
		match index:
			0:
				_spade(canvas_item, at, pip_height, ink)
			1:
				_heart(canvas_item, at, pip_height, ink)
			2:
				_club(canvas_item, at, pip_height, ink)
			3:
				_diamond(canvas_item, at, pip_height, ink)


static func _heart(canvas_item: RID, at: Vector2, pip_height: float, ink: Color) -> void:
	var lobe: float = pip_height * 0.26
	for side: float in [-1.0, 1.0]:
		RenderingServer.canvas_item_add_circle(
			canvas_item, at + Vector2(side * lobe, -pip_height * 0.18), lobe, ink
		)
	var point: PackedVector2Array = [
		at + Vector2(-lobe * 2.0, -pip_height * 0.12),
		at + Vector2(lobe * 2.0, -pip_height * 0.12),
		at + Vector2(0.0, pip_height * 0.5),
	]
	RenderingServer.canvas_item_add_polygon(canvas_item, point, [ink])


static func _spade(canvas_item: RID, at: Vector2, pip_height: float, ink: Color) -> void:
	var lobe: float = pip_height * 0.24
	for side: float in [-1.0, 1.0]:
		RenderingServer.canvas_item_add_circle(
			canvas_item, at + Vector2(side * lobe, pip_height * 0.08), lobe, ink
		)
	var point: PackedVector2Array = [
		at + Vector2(-lobe * 2.0, 0.0),
		at + Vector2(0.0, -pip_height * 0.5),
		at + Vector2(lobe * 2.0, 0.0)
	]
	RenderingServer.canvas_item_add_polygon(canvas_item, point, [ink])
	_stem(canvas_item, at, pip_height, ink)


static func _club(canvas_item: RID, at: Vector2, pip_height: float, ink: Color) -> void:
	var lobe: float = pip_height * 0.2
	for offset: Vector2 in [Vector2(0.0, -0.24), Vector2(-0.22, 0.06), Vector2(0.22, 0.06)]:
		RenderingServer.canvas_item_add_circle(canvas_item, at + offset * pip_height, lobe, ink)
	_stem(canvas_item, at, pip_height, ink)


static func _diamond(canvas_item: RID, at: Vector2, pip_height: float, ink: Color) -> void:
	var half: Vector2 = Vector2(pip_height * 0.36, pip_height * 0.5)
	var shape: PackedVector2Array = [
		at + Vector2(0.0, -half.y),
		at + Vector2(half.x, 0.0),
		at + Vector2(0.0, half.y),
		at + Vector2(-half.x, 0.0),
	]
	RenderingServer.canvas_item_add_polygon(canvas_item, shape, [ink])


static func _stem(canvas_item: RID, at: Vector2, pip_height: float, ink: Color) -> void:
	var foot: PackedVector2Array = [
		at + Vector2(-pip_height * 0.06, pip_height * 0.1),
		at + Vector2(pip_height * 0.06, pip_height * 0.1),
		at + Vector2(pip_height * 0.2, pip_height * 0.5),
		at + Vector2(-pip_height * 0.2, pip_height * 0.5),
	]
	RenderingServer.canvas_item_add_polygon(canvas_item, foot, [ink])
