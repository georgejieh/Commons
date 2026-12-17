class_name SealTray
extends Control
## The wooden tray of name seals under the register: three rows of eight compartments, one
## offered surname standing in each, centred on its compartment's floor.

## Seals in each row of the tray.
const COLUMNS: int = 8

## The seals in the order offered, row by row.
var seals: Array[NameSeal] = []

var _layout: RegisterLayout = ArrivalDesk.LAYOUT
var _art: Texture2D = RoomKit.art(RoomParts.SEAL_TRAY)


func _init(offered: Array[String]) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = _art.get_size()
	for index: int in offered.size():
		var seal: NameSeal = NameSeal.new(offered[index])
		add_child(seal)
		seal.size = _layout.seal_size
		seal.position = floor_rect(index).get_center() - _layout.seal_size / 2.0
		seals.append(seal)


## The floor of the compartment seal `index` stands in, in the tray's pixels.
func floor_rect(index: int) -> Rect2:
	var across: Vector2 = _layout.floors_x[index % COLUMNS]
	var down: Vector2 = _layout.floors_y[floori(float(index) / COLUMNS)]
	return Rect2(across.x, down.x, across.y - across.x, down.y - down.x)


## The tray's painted pixels, in its own pixels.
func painted() -> Rect2:
	return ArtSilhouette.used(_art)


func _draw() -> void:
	RoomShadow.draw(get_canvas_item(), painted(), RoomShadow.Kind.STANDS)
	draw_texture(_art, Vector2.ZERO)
