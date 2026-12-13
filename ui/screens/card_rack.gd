class_name CardRack
extends Control
## Small rack a card stands in on the state store's deck stall: the rack's back is drawn behind
## the card and its lip over the card's foot.

## Distance the rack extends past the card on each side, in pixels.
const REACH: float = 8.0
## Fraction of the rack's height that the lip takes, at its foot.
const LIP: float = 0.34
## Height of the rack, in pixels.
const TALL: float = 38.0
## Distance the rack extends below the card's foot, in pixels.
const UNDER: float = 4.0

var _back: Control = _layer(_draw_back)
var _lip: Control = _layer(_draw_lip)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_back)
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Adds the rack's lip over the card; call after the card is added.
func add_lip() -> void:
	add_child(_lip)
	_lip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _layer(draw_callback: Callable) -> Control:
	var layer: Control = Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.draw.connect(draw_callback)
	return layer


## Returns the rack's painted box in its own pixels at its minimum size; it extends past the
## card's box on each side.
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
	var source_region: Rect2 = Rect2(0.0, extent.y * (1.0 - LIP), extent.x, extent.y * LIP)
	var box: Rect2 = _place()
	var lip_height: float = box.size.y * LIP
	var lip_rect: Rect2 = Rect2(box.position.x, box.end.y - lip_height, box.size.x, lip_height)
	_lip.draw_texture_rect_region(sprite, lip_rect, source_region)
