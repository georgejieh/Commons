class_name CardRack
extends Control
## A small card standing in its rack (ADR 0044), on the state store's deck stall: the
## rack's back behind the card, and its lip over the card's foot, so the card stands in it.

## How far the rack reaches past the card at each side, in pixels.
const REACH: float = 8.0
## The share of the rack's height its lip takes, at its foot.
const LIP: float = 0.34
## How tall the rack is, in pixels.
const TALL: float = 38.0
## How far under the card's foot the rack stands, in pixels.
const UNDER: float = 4.0

var _back: Control = _layer(_draw_back)
var _lip: Control = _layer(_draw_lip)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_back)
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Puts the rack's lip over what has been stood in it.
func add_lip() -> void:
	add_child(_lip)
	_lip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _layer(drawn: Callable) -> Control:
	var made: Control = Control.new()
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.draw.connect(drawn)
	return made


## The rack's painted box in its own pixels, as it stands at its own size: it reaches
## past the card's box at each side.
func painted() -> Rect2:
	return ArtSilhouette.in_rect(RoomKit.art(RoomParts.RACK), _place(custom_minimum_size))


func _place(extent: Vector2 = size) -> Rect2:
	var top: float = extent.y + UNDER - TALL
	return Rect2(-REACH, top, extent.x + REACH * 2.0, TALL)


func _draw_back() -> void:
	RoomShadow.draw(_back.get_canvas_item(), _place(), RoomShadow.Kind.STANDS)
	_back.draw_texture_rect(RoomKit.art(RoomParts.RACK), _place(), false)


func _draw_lip() -> void:
	var sprite: Texture2D = RoomKit.art(RoomParts.RACK)
	var extent: Vector2 = sprite.get_size()
	var from: Rect2 = Rect2(0.0, extent.y * (1.0 - LIP), extent.x, extent.y * LIP)
	var box: Rect2 = _place()
	var tall: float = box.size.y * LIP
	var over: Rect2 = Rect2(box.position.x, box.end.y - tall, box.size.x, tall)
	_lip.draw_texture_rect_region(sprite, over, from)
