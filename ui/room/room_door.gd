class_name RoomDoor
extends Button
## A door button in the room's doorway, with its text on a notice pinned to it. The door
## swings open and the floor light grows on hover or focus, with a gold glow behind the leaf
## and the notice (RoomGlow). Opens wide from half open at rest, or half open from shut.

## Metadata key holding the tween that opens the door.
const OPEN_META: StringName = &"room_door_open"
## Distance of the door's hinge across the doorway, in pixels.
const HINGE: float = 6.0
## How much taller than the doorway the door is drawn, as it swings toward the viewer.
const NEAR: float = 1.03
## Minimum gap between the notice and the screen's right edge, in pixels.
const EDGE: float = 12.0
## Seed for the notice's wear.
const NOTICE: int = 29
## Size of the floor light: width across the doorway and length past the sill, in pixels.
const LIGHT: Vector2 = Vector2(18.0, 118.0)

## Average paint colour of each drawing, by file.
static var _paints: Dictionary[String, Color] = {}

## Layer drawing the floor light and the door leaf.
var leaf_layer: Control = Control.new()
## Layer drawing the notice and its pins, over the leaf.
var notice_layer: Control = Control.new()
## Glow behind the leaf.
var leaf_glow: RoomGlow = null
## Glow behind the notice, over the leaf.
var notice_glow: RoomGlow = null

var _rest: String
var _opened: String
var _hovered: bool = false
## How far open the door is shown, from rest (0) to open (1).
var _open: float = 0.0
## The doorway and the notice rectangles, in this button's pixels.
var _doorway: Rect2
var _notice: Rect2
## Content margins keeping the text inside the notice's border, shared by all states.
var _margins: StyleBoxEmpty = StyleBoxEmpty.new()


## Creates a door with `words` on its notice. When `shut`, it is closed at rest and only
## half opens.
func _init(words: String, shut: bool) -> void:
	theme_type_variation = CommonsTheme.PRIMARY
	text = words
	_rest = RoomParts.DOOR_CLOSED if shut else RoomParts.DOOR_HALF
	_opened = RoomParts.DOOR_HALF if shut else RoomParts.DOOR_WIDE
	RoomKit.dark_words(self)
	autowrap_mode = TextServer.AUTOWRAP_WORD
	for state: String in RoomKit.STATES + PackedStringArray(["focus"]):
		add_theme_stylebox_override(state, _margins)
	leaf_layer.draw.connect(_draw_leaf)
	notice_layer.draw.connect(_draw_notice)
	# Draw order: the notice and its text over the leaf, each over its own glow.
	for layer: Control in [leaf_layer, notice_layer]:
		layer.show_behind_parent = true
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	leaf_glow = RoomGlow.behind(self, _leaf_shape, 0)
	notice_glow = RoomGlow.behind(self, _notice_shape, 2)
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	focus_entered.connect(_show_state)
	focus_exited.connect(_show_state)


## Places the door in the doorway of a `screen` of the given size; `parent_origin` is the
## parent's corner on screen.
func stand(screen: Vector2, parent_origin: Vector2) -> void:
	var doorway: Rect2 = RoomBackdrop.doorway(screen)
	var notice: Rect2 = _notice_in(doorway, screen)
	var reached: Rect2 = doorway
	reached.size.y *= RoomKit.ROOM.door_reach
	var whole: Rect2 = reached.merge(notice)
	_doorway = Rect2(doorway.position - whole.position, doorway.size)
	_notice = Rect2(notice.position - whole.position, notice.size)
	_take_margins(whole.size)
	position = whole.position - parent_origin
	size = whole.size
	_redraw()


## Screen position of the doorway's centre.
func way_out() -> Vector2:
	return global_position + _doorway.get_center()


## True while the door shows its open state or is moving toward it.
func shows_open() -> bool:
	return _hovered or has_focus()


## How far open the door is drawn, from rest (0) to open (1).
func openness() -> float:
	return _open


## The doorway rectangle in screen coordinates.
func doorway_on_screen() -> Rect2:
	return Rect2(global_position + _doorway.position, _doorway.size)


## The notice rectangle in screen coordinates.
func notice_on_screen() -> Rect2:
	return Rect2(global_position + _notice.position, _notice.size)


## Notice rectangle sized to its text: one line if it fits beside the wall's props, else
## wrapped.
func _notice_in(doorway: Rect2, screen: Vector2) -> Rect2:
	var inset: Vector2 = RoomKit.ROOM.notice_inset
	var font: Font = get_theme_font("font")
	var px: int = get_theme_font_size("font_size")
	var most: float = screen.x - EDGE - doorway.position.x - inset.x * 2.0
	var line: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var width: float = minf(ceilf(line), most)
	var height: float = (
		font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, width + 1.0, px).y
	)
	var extent: Vector2 = Vector2(width + 1.0, height) + inset * 2.0
	var middle: Vector2 = Vector2(
		minf(doorway.get_center().x, screen.x - EDGE - extent.x / 2.0),
		doorway.position.y + doorway.size.y * RoomKit.ROOM.notice_at
	)
	return Rect2((middle - extent / 2.0).floor(), extent)


## Sets the text margins to keep it inside the notice's border, for a door of size `whole`.
func _take_margins(whole: Vector2) -> void:
	var inset: Vector2 = RoomKit.ROOM.notice_inset
	# Batch the four margin changes into one theme update.
	begin_bulk_theme_override()
	_margins.content_margin_left = _notice.position.x + inset.x
	var band: float = RoomKit.ROOM.notice_band
	_margins.content_margin_top = _notice.position.y + inset.y + band
	_margins.content_margin_right = whole.x - _notice.end.x + inset.x
	_margins.content_margin_bottom = whole.y - _notice.end.y + inset.y - band
	end_bulk_theme_override()


func _on_hover(on: bool) -> void:
	_hovered = on
	if on:
		Audio.fill(AudioEvents.MOTION_HOVER)
	_show_state()


func _show_state() -> void:
	var target: float = 1.0 if shows_open() else 0.0
	_redraw()
	if UiMotion.reduced():
		_set_open(target)
		return
	var tween: Tween = UiMotion.hold(self, OPEN_META, create_tween())
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_method(_set_open, _open, target, RoomKit.ROOM.open_time)


# The notice only changes with focus, and _show_state redraws it then.
func _set_open(share: float) -> void:
	_open = share
	leaf_layer.queue_redraw()
	leaf_glow.queue_redraw()


func _redraw() -> void:
	for layer: Control in [leaf_glow, leaf_layer, notice_glow, notice_layer]:
		layer.queue_redraw()


func _draw_leaf() -> void:
	_draw_light()
	var canvas_item: RID = leaf_layer.get_canvas_item()
	var leaf: Rect2 = _leaf()
	RoomShadow.draw(canvas_item, leaf, RoomShadow.Kind.STANDS)
	RoomKit.art(shown_art()).draw_rect(canvas_item, leaf, false, leaf_ink())


## Tint that makes the shown drawing's average paint match the rest drawing's, so the door
## keeps one colour as it swings.
func leaf_ink() -> Color:
	if shown_art() == _rest:
		return Color.WHITE
	var rest: Color = RoomDoor.paint(RoomKit.art(_rest))
	var shown: Color = RoomDoor.paint(RoomKit.art(shown_art()))
	return Color(rest.r / shown.r, rest.g / shown.g, rest.b / shown.b)


## Average colour of `sprite`'s opaque pixels, computed once per drawing.
static func paint(sprite: Texture2D) -> Color:
	var key: String = sprite.resource_path
	if _paints.has(key):
		return _paints[key]
	var image: Image = sprite.get_image()
	var average: Color = Color.WHITE
	if image != null:
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBAF)
		image.premultiply_alpha()
		# Each halving averages four pixels; the remaining strip is summed.
		while image.get_width() > 1 and image.get_height() > 1:
			image.shrink_x2()
		var sum: Color = Color(0.0, 0.0, 0.0, 0.0)
		for y: int in image.get_height():
			for x: int in image.get_width():
				sum += image.get_pixel(x, y)
		if sum.a > 0.0:
			average = Color(sum.r / sum.a, sum.g / sum.a, sum.b / sum.a)
	_paints[key] = average
	return average


## Draws the leaf shifted by `offset` in `color`, for its glow.
func _leaf_shape(canvas_item: RID, offset: Vector2, color: Color) -> void:
	var leaf: Rect2 = _leaf()
	RoomKit.art(shown_art()).draw_rect(
		canvas_item, Rect2(leaf.position + offset, leaf.size), false, color
	)


## Draws the notice paper shifted by `offset` in `color`, for its glow.
func _notice_shape(canvas_item: RID, offset: Vector2, color: Color) -> void:
	RenderingServer.canvas_item_add_rect(
		canvas_item, Rect2(_notice.position + offset, _notice.size), color
	)


## Part name of the door drawing shown now: the rest drawing in the first half of opening,
## the open drawing in the second.
func shown_art() -> String:
	return _opened if _open > 0.5 else _rest


func _draw_notice() -> void:
	var canvas_item: RID = notice_layer.get_canvas_item()
	var wear_level: float = BowlGrime.wear()
	RoomShadow.draw(canvas_item, _notice, RoomShadow.Kind.HANGS)
	CampaignPaper.leaflet(notice_layer, _notice, false, wear_level, NOTICE, RoomKit.paper())
	_draw_pins(canvas_item)


## Rectangle of the door leaf from its hinge, interpolating the two drawings' widths so the
## door turns smoothly.
func _leaf() -> Rect2:
	var height: float = _doorway.size.y * NEAR
	var width: float = lerpf(_wide(_rest, height), _wide(_opened, height), _open)
	var top: float = _doorway.end.y - height
	return Rect2(_doorway.position.x + HINGE, top, width, height)


## Width of a door drawing at `height`; the shut door fills the doorway.
func _wide(part_name: String, height: float) -> float:
	if part_name == RoomParts.DOOR_CLOSED:
		return _doorway.size.x - HINGE
	var sprite: Texture2D = RoomKit.art(part_name)
	var width: float = height * sprite.get_width() / sprite.get_height()
	return width * (RoomKit.ROOM.half_open_wide if part_name == RoomParts.DOOR_HALF else 1.0)


## Draws the light the door lets in on the floor, tinted by the village's decay.
func _draw_light() -> void:
	var room: StoreRoom = RoomKit.ROOM
	var shut: bool = _rest == RoomParts.DOOR_CLOSED
	var least: float = 0.0 if shut else room.floor_light.x
	var most: float = room.floor_light.x if shut else room.floor_light.y
	var light: Color = RoomLeaving.light()
	light.a = lerpf(least, most, _open)
	var gone: Color = Color(light, 0.0)
	var sill: float = _doorway.end.y
	var floor_light: PackedVector2Array = [
		Vector2(_doorway.position.x + HINGE, sill),
		Vector2(_doorway.end.x, sill),
		Vector2(_doorway.end.x, sill + LIGHT.y),
		Vector2(_doorway.position.x + LIGHT.x, sill + LIGHT.y),
	]
	leaf_layer.draw_polygon(floor_light, [light, light, gone, gone])


## Draws the two pins the notice hangs from.
func _draw_pins(canvas_item: RID) -> void:
	var width: float = RoomKit.ROOM.pin_width
	for x: float in [_notice.position.x + width * 0.8, _notice.end.x - width * 0.8]:
		RoomKit.pin(canvas_item, Vector2(x, _notice.position.y + 2.0))
