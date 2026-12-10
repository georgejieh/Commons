class_name BackFan
extends Control
## A villager's cards left as a small fan of card backs on their registration card (ADR
## 0046): one back for each card, at most fan_most, as many as the room beside the count
## holds, fan_step apart so each shows its own dark edge. The front back is a picture of
## its own, which carries the dread's eye (BackEyes); the rest are drawn behind it, turned
## a little further each. Each back's corners are cut round as a card's are, scaled to its
## size (CardStock.CORNERS) but never under fan_corner, and so is the dark edge under it.
## It never takes a click.

## The front back, which carries the dread's eye.
var front: TextureRect = TextureRect.new()
var _desk: DeskTop = TableDesk.DESK
var _shown: int = 1


func _init(back_size: Vector2) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.custom_minimum_size = back_size
	front.size = back_size
	front.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	front.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	# The fan draws the front back itself, cut round; the picture holds its place and the
	# eye drawn over it.
	front.self_modulate = Color.TRANSPARENT
	add_child(front)
	custom_minimum_size = back_size


## Shows cards backs, as many as room holds, the front one at the fan's right.
func show_cards(cards: int, room: float) -> void:
	var back: Vector2 = front.custom_minimum_size
	var most: int = _desk.fan_most
	if is_finite(room):
		most = mini(most, 1 + maxi(floori((room - back.x) / _desk.fan_step), 0))
	_shown = clampi(cards, 1, most)
	custom_minimum_size = Vector2(back.x + (_shown - 1) * _desk.fan_step, back.y)
	front.position = Vector2((_shown - 1) * _desk.fan_step, 0.0)
	front.visible = cards > 0
	queue_redraw()


## How far the fan's backs reach below its foot as drawn, turned and edged, in pixels.
func overhang() -> float:
	var back: Vector2 = front.custom_minimum_size
	var turn: float = deg_to_rad(_desk.fan_turn)
	return (back.x / 2.0 + _desk.fan_edge) * sin(turn) + _desk.fan_edge * cos(turn)


## The box the fan's paint covers, every back turned as drawn and its dark edge round it,
## in the fan's own pixels: the first back's turn carries its top past the fan's own box.
func painted() -> Rect2:
	var back: Vector2 = front.custom_minimum_size
	var edge: Rect2 = Rect2(front.position, back).grow(_desk.fan_edge)
	var box: Rect2 = edge
	for index: int in _shown - 1:
		var turn: float = deg_to_rad(
			-_desk.fan_turn * float(_shown - 1 - index) / maxf(_shown - 1, 1)
		)
		var foot: Transform2D = Transform2D(
			turn, Vector2(index * _desk.fan_step + back.x / 2.0, back.y)
		)
		var face: Rect2 = Rect2(Vector2(-back.x / 2.0, -back.y), back).grow(_desk.fan_edge)
		for corner: Vector2 in [
			face.position,
			face.end,
			Vector2(face.end.x, face.position.y),
			Vector2(face.position.x, face.end.y)
		]:
			box = box.expand(foot * corner)
	return box


## How many backs the fan shows, for tests.
func shown() -> int:
	return _shown if front.visible else 0


func _draw() -> void:
	if front.texture == null or not front.visible:
		return
	var back: Vector2 = front.custom_minimum_size
	for index: int in _shown - 1:
		var turn: float = deg_to_rad(
			-_desk.fan_turn * float(_shown - 1 - index) / maxf(_shown - 1, 1)
		)
		var foot: Vector2 = Vector2(index * _desk.fan_step + back.x / 2.0, back.y)
		draw_set_transform(foot, turn)
		var face: Rect2 = Rect2(Vector2(-back.x / 2.0, -back.y), back)
		_draw_back(face)
	draw_set_transform(Vector2.ZERO)
	_draw_back(Rect2(front.position, back))


## The radii a back wide across is cut round at, corner by corner from its top left: a
## card's own at its size, never under fan_corner.
static func corners(wide: float) -> Array[float]:
	var made: Array[float] = []
	for radius: float in CardStock.CORNERS:
		made.append(maxf(radius * wide / CardStock.CARD.x, TableDesk.DESK.fan_corner))
	return made


## One back at face, its corners cut round as corners() gives, over its dark edge.
func _draw_back(face: Rect2) -> void:
	var radii: Array[float] = corners(face.size.x)
	var edged: Array[float] = []
	for radius: float in radii:
		edged.append(radius + _desk.fan_edge)
	draw_colored_polygon(PaperCut.rounded(face.grow(_desk.fan_edge), edged), _desk.fan_edge_ink)
	var outline: PackedVector2Array = PaperCut.rounded(face, radii)
	var uvs: PackedVector2Array = []
	for point: Vector2 in outline:
		uvs.append((point - face.position) / face.size)
	draw_colored_polygon(outline, Color.WHITE, uvs, front.texture)
