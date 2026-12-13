class_name BackFan
extends Control
## Fan of card backs showing a villager's remaining cards: one back per card, up to fan_most
## and as many as fit beside the count, fan_step apart. The front back carries the dread's eye
## (BackEyes); the others are drawn behind it, each turned further. Corners are rounded like a
## card's, never below fan_corner. Ignores clicks.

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
	# The fan draws the front back itself with rounded corners; the texture only holds the
	# place for the eye.
	front.self_modulate = Color.TRANSPARENT
	add_child(front)
	custom_minimum_size = back_size


## Shows `cards` backs, limited by `room` (a width, may be INF), with the front back at the right.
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


## How far the turned, edged backs reach below the fan's bottom, in pixels.
func overhang() -> float:
	var back: Vector2 = front.custom_minimum_size
	var turn_angle: float = deg_to_rad(_desk.fan_turn)
	return (back.x / 2.0 + _desk.fan_edge) * sin(turn_angle) + _desk.fan_edge * cos(turn_angle)


## Bounding box of everything the fan paints, in its own pixels: every turned back with its
## dark edge. The turn carries the first back's top outside the fan's own rect.
func painted() -> Rect2:
	var back: Vector2 = front.custom_minimum_size
	var edge: Rect2 = Rect2(front.position, back).grow(_desk.fan_edge)
	var box: Rect2 = edge
	for index: int in _shown - 1:
		var turn_angle: float = deg_to_rad(
			-_desk.fan_turn * float(_shown - 1 - index) / maxf(_shown - 1, 1)
		)
		var foot: Transform2D = Transform2D(
			turn_angle, Vector2(index * _desk.fan_step + back.x / 2.0, back.y)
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
		var turn_angle: float = deg_to_rad(
			-_desk.fan_turn * float(_shown - 1 - index) / maxf(_shown - 1, 1)
		)
		var foot: Vector2 = Vector2(index * _desk.fan_step + back.x / 2.0, back.y)
		draw_set_transform(foot, turn_angle)
		var face: Rect2 = Rect2(Vector2(-back.x / 2.0, -back.y), back)
		_draw_back(face)
	draw_set_transform(Vector2.ZERO)
	_draw_back(Rect2(front.position, back))


## Corner radii, from the top left, for a back `back_width` pixels wide: a card's radii
## scaled to that width, never below fan_corner.
static func corners(back_width: float) -> Array[float]:
	var scaled_radii: Array[float] = []
	for radius: float in CardStock.CORNERS:
		scaled_radii.append(maxf(radius * back_width / CardStock.CARD.x, TableDesk.DESK.fan_corner))
	return scaled_radii


## Draws one back in `face` with rounded corners (see corners()) over its dark edge.
func _draw_back(face: Rect2) -> void:
	var radii: Array[float] = corners(face.size.x)
	var edge_radii: Array[float] = []
	for radius: float in radii:
		edge_radii.append(radius + _desk.fan_edge)
	draw_colored_polygon(
		PaperCut.rounded(face.grow(_desk.fan_edge), edge_radii), _desk.fan_edge_ink
	)
	var outline: PackedVector2Array = PaperCut.rounded(face, radii)
	var uvs: PackedVector2Array = []
	for point: Vector2 in outline:
		uvs.append((point - face.position) / face.size)
	draw_colored_polygon(outline, Color.WHITE, uvs, front.texture)
