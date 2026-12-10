class_name TileInk
extends RefCounted
## The faces inked on the Sort tile (ADR 0046): its banded side carries four suit pips
## while the hand is sorted by suit, and its plain side the letters of the sort in force,
## by rank or by groups, so the tile says what it sorts by whichever face is up. Drawn in
## code over the painted tile, moved with it. The letters are part of the tile's picture
## and are sized to it, as a card's rank is (the text scan's art exemption).

## The share of the tile's height the letters stand.
const LETTERS: float = 0.42
## The share of the tile's height a pip stands.
const PIP: float = 0.3


## The letters on the tile's plain face for mode, or none where it shows its banded face.
static func face_letters(mode: HandView.Sort) -> String:
	match mode:
		HandView.Sort.RANK:
			return TranslationServer.translate("sort.tile.rank")
		HandView.Sort.GROUPS:
			return TranslationServer.translate("sort.tile.groups")
	return ""


## Inks face, a tile's picture drawn in box, on to: the pips on the banded face, and on the
## plain one letters now, or letters_before while the face shown is the one it turned from.
static func draw(
	to: RID, box: Rect2, face: Texture2D, before: bool, letters: String, letters_before: String
) -> void:
	var centre: Vector2 = box.get_center()
	if face == RoomKit.art(RoomParts.TILE_TURNED):
		_pips(to, centre, box.size.y * PIP)
		return
	var font: Font = ScreenKit.DISPLAY_BOLD
	var px: int = roundi(box.size.y * LETTERS)
	var foot: float = centre.y + (font.get_ascent(px) - font.get_descent(px)) / 2.0
	var at: Vector2 = Vector2(box.position.x, foot)
	var ink: Color = Color(ScreenKit.INK, 0.85)
	var shown: String = letters_before if before else letters
	font.draw_string(to, at, shown, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, px, ink)


## The four suits in a row across the band, in the paper's light, red suits and black alike.
static func _pips(to: RID, centre: Vector2, tall: float) -> void:
	var ink: Color = ScreenKit.STYLE.paper_bright
	var step: float = tall * 1.35
	for index: int in 4:
		var at: Vector2 = centre + Vector2((float(index) - 1.5) * step, 0.0)
		match index:
			0:
				_spade(to, at, tall, ink)
			1:
				_heart(to, at, tall, ink)
			2:
				_club(to, at, tall, ink)
			3:
				_diamond(to, at, tall, ink)


static func _heart(to: RID, at: Vector2, tall: float, ink: Color) -> void:
	var lobe: float = tall * 0.26
	for side: float in [-1.0, 1.0]:
		RenderingServer.canvas_item_add_circle(
			to, at + Vector2(side * lobe, -tall * 0.18), lobe, ink
		)
	var point: PackedVector2Array = [
		at + Vector2(-lobe * 2.0, -tall * 0.12),
		at + Vector2(lobe * 2.0, -tall * 0.12),
		at + Vector2(0.0, tall * 0.5),
	]
	RenderingServer.canvas_item_add_polygon(to, point, [ink])


static func _spade(to: RID, at: Vector2, tall: float, ink: Color) -> void:
	var lobe: float = tall * 0.24
	for side: float in [-1.0, 1.0]:
		RenderingServer.canvas_item_add_circle(
			to, at + Vector2(side * lobe, tall * 0.08), lobe, ink
		)
	var point: PackedVector2Array = [
		at + Vector2(-lobe * 2.0, 0.0),
		at + Vector2(0.0, -tall * 0.5),
		at + Vector2(lobe * 2.0, 0.0)
	]
	RenderingServer.canvas_item_add_polygon(to, point, [ink])
	_stem(to, at, tall, ink)


static func _club(to: RID, at: Vector2, tall: float, ink: Color) -> void:
	var lobe: float = tall * 0.2
	for offset: Vector2 in [Vector2(0.0, -0.24), Vector2(-0.22, 0.06), Vector2(0.22, 0.06)]:
		RenderingServer.canvas_item_add_circle(to, at + offset * tall, lobe, ink)
	_stem(to, at, tall, ink)


static func _diamond(to: RID, at: Vector2, tall: float, ink: Color) -> void:
	var half: Vector2 = Vector2(tall * 0.36, tall * 0.5)
	var shape: PackedVector2Array = [
		at + Vector2(0.0, -half.y),
		at + Vector2(half.x, 0.0),
		at + Vector2(0.0, half.y),
		at + Vector2(-half.x, 0.0),
	]
	RenderingServer.canvas_item_add_polygon(to, shape, [ink])


static func _stem(to: RID, at: Vector2, tall: float, ink: Color) -> void:
	var foot: PackedVector2Array = [
		at + Vector2(-tall * 0.06, tall * 0.1),
		at + Vector2(tall * 0.06, tall * 0.1),
		at + Vector2(tall * 0.2, tall * 0.5),
		at + Vector2(-tall * 0.2, tall * 0.5),
	]
	RenderingServer.canvas_item_add_polygon(to, foot, [ink])
