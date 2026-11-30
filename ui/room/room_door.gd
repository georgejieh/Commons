class_name RoomDoor
extends Button
## The way on, as a door in the room's doorway (ADR 0044): its words are on a notice pinned
## flat to it, as large as the words need, and the doorway over the counter takes the press. Hovered
## or focused it swings open, and the light on the floor grows. The state store's door
## stands half open at rest; the black market's is shut, and opens half way. While the
## hand is on it or it has the focus, a soft gold glow stands behind the door's leaf and
## behind its notice, in their own shapes (RoomGlow).

## Where the door keeps the tween that opens it.
const OPEN_META: StringName = &"room_door_open"
## Where the door's hinge is, across the doorway, in pixels.
const HINGE: float = 6.0
## How much taller than the doorway the door stands: it swings toward the eye.
const NEAR: float = 1.03
## The least room between the notice and the screen's right edge, in pixels.
const EDGE: float = 12.0
## The seed the notice's wear is drawn from.
const NOTICE: int = 29
## The light on the floor, across the doorway and down from its sill, in pixels: its foot
## runs past the sill toward the eye.
const LIGHT: Vector2 = Vector2(18.0, 118.0)

## Each drawing's average paint, by its file.
static var _paints: Dictionary[String, Color] = {}

## The light and the leaf; for tests.
var leaf_layer: Control = Control.new()
## The notice with its pins, over everything of the leaf's; for tests.
var notice_layer: Control = Control.new()
## The glow behind the leaf; for tests.
var leaf_glow: RoomGlow = null
## The glow behind the notice, over the leaf; for tests.
var notice_glow: RoomGlow = null

var _rest: String
var _opened: String
var _hovered: bool = false
## How far open the door is shown, from its rest (0) to its open state (1).
var _open: float = 0.0
## The doorway and the notice, in this button's own pixels.
var _doorway: Rect2
var _notice: Rect2
## The words keep to the notice, inside its border: one box for every state.
var _margins: StyleBoxEmpty = StyleBoxEmpty.new()


## The door with words on its notice; shut at rest, and only half open in answer, when
## shut is set.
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
	# In the order they are drawn: the notice, with its words, over the leaf, each over its
	# own glow.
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


## Stands the door in the doorway of a screen; from is where its parent's corner is there.
func stand(screen: Vector2, from: Vector2) -> void:
	var doorway: Rect2 = RoomBackdrop.doorway(screen)
	var notice: Rect2 = _notice_in(doorway, screen)
	var reached: Rect2 = doorway
	reached.size.y *= RoomKit.ROOM.door_reach
	var whole: Rect2 = reached.merge(notice)
	_doorway = Rect2(doorway.position - whole.position, doorway.size)
	_notice = Rect2(notice.position - whole.position, notice.size)
	_take_margins(whole.size)
	position = whole.position - from
	size = whole.size
	_redraw()


## Where the way out is on the screen: the middle of the doorway.
func way_out() -> Vector2:
	return global_position + _doorway.get_center()


## True while the door shows its open state, or is on its way to it.
func shows_open() -> bool:
	return _hovered or has_focus()


## How far open the door is drawn, from its rest (0) to its open state (1), for tests.
func openness() -> float:
	return _open


## The doorway the door stands in on the screen, for tests.
func doorway_on_screen() -> Rect2:
	return Rect2(global_position + _doorway.position, _doorway.size)


## The notice on the screen, for tests.
func notice_on_screen() -> Rect2:
	return Rect2(global_position + _notice.position, _notice.size)


## The notice as large as its words need: one line where the room beside the wall's things
## allows, or wrapped between words.
func _notice_in(doorway: Rect2, screen: Vector2) -> Rect2:
	var inset: Vector2 = RoomKit.ROOM.notice_inset
	var font: Font = get_theme_font("font")
	var px: int = get_theme_font_size("font_size")
	var most: float = screen.x - EDGE - doorway.position.x - inset.x * 2.0
	var line: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var wide: float = minf(ceilf(line), most)
	var tall: float = (
		font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, wide + 1.0, px).y
	)
	var extent: Vector2 = Vector2(wide + 1.0, tall) + inset * 2.0
	var middle: Vector2 = Vector2(
		minf(doorway.get_center().x, screen.x - EDGE - extent.x / 2.0),
		doorway.position.y + doorway.size.y * RoomKit.ROOM.notice_at
	)
	return Rect2((middle - extent / 2.0).floor(), extent)


## Keeps the words to the notice, inside its border, for a door of size whole.
func _take_margins(whole: Vector2) -> void:
	var inset: Vector2 = RoomKit.ROOM.notice_inset
	# One change of the theme for the four margins, not one for each.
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
	var to: float = 1.0 if shows_open() else 0.0
	_redraw()
	if UiMotion.reduced():
		_set_open(to)
		return
	var tween: Tween = UiMotion.hold(self, OPEN_META, create_tween())
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_method(_set_open, _open, to, RoomKit.ROOM.open_time)


# The notice changes only with the focus, which _show_state redraws it for.
func _set_open(share: float) -> void:
	_open = share
	leaf_layer.queue_redraw()
	leaf_glow.queue_redraw()


func _redraw() -> void:
	for layer: Control in [leaf_glow, leaf_layer, notice_glow, notice_layer]:
		layer.queue_redraw()


func _draw_leaf() -> void:
	_draw_light()
	var to: RID = leaf_layer.get_canvas_item()
	var leaf: Rect2 = _leaf()
	RoomShadow.draw(to, leaf, RoomShadow.Kind.STANDS)
	RoomKit.art(shown_art()).draw_rect(to, leaf, false, leaf_ink())


## What the drawing shown now is multiplied by so its paint is the rest drawing's colour:
## the painter's open door came out a little darker than the half-open one, and the door
## must keep one colour as it swings.
func leaf_ink() -> Color:
	if shown_art() == _rest:
		return Color.WHITE
	var rest: Color = RoomDoor.paint(RoomKit.art(_rest))
	var shown: Color = RoomDoor.paint(RoomKit.art(shown_art()))
	return Color(rest.r / shown.r, rest.g / shown.g, rest.b / shown.b)


## The average colour of a drawing's paint, its clear pixels left out; worked out once a
## drawing.
static func paint(sprite: Texture2D) -> Color:
	var key: String = sprite.resource_path
	if _paints.has(key):
		return _paints[key]
	var image: Image = sprite.get_image()
	var found: Color = Color.WHITE
	if image != null:
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBAF)
		image.premultiply_alpha()
		# Each halving averages four pixels; the strip left is summed.
		while image.get_width() > 1 and image.get_height() > 1:
			image.shrink_x2()
		var mean: Color = Color(0.0, 0.0, 0.0, 0.0)
		for y: int in image.get_height():
			for x: int in image.get_width():
				mean += image.get_pixel(x, y)
		if mean.a > 0.0:
			found = Color(mean.r / mean.a, mean.g / mean.a, mean.b / mean.a)
	_paints[key] = found
	return found


## The leaf in its own shape, moved by offset, for its glow.
func _leaf_shape(to: RID, offset: Vector2, strength: Color) -> void:
	var leaf: Rect2 = _leaf()
	RoomKit.art(shown_art()).draw_rect(
		to, Rect2(leaf.position + offset, leaf.size), false, strength
	)


## The notice's paper, moved by offset, for its glow.
func _notice_shape(to: RID, offset: Vector2, strength: Color) -> void:
	RenderingServer.canvas_item_add_rect(
		to, Rect2(_notice.position + offset, _notice.size), strength
	)


## The drawing of the door as it stands now: its rest in the first half of its way open
## and its open state in the second.
func shown_art() -> String:
	return _opened if _open > 0.5 else _rest


func _draw_notice() -> void:
	var to: RID = notice_layer.get_canvas_item()
	var worn: float = BowlGrime.wear()
	RoomShadow.draw(to, _notice, RoomShadow.Kind.HANGS)
	CampaignPaper.leaflet(notice_layer, _notice, false, worn, NOTICE, RoomKit.paper())
	_draw_pins(to)


## The door as it stands now, from its hinge: as wide as the two drawings of it give
## between them, so it turns rather than jumps.
func _leaf() -> Rect2:
	var tall: float = _doorway.size.y * NEAR
	var wide: float = lerpf(_wide(_rest, tall), _wide(_opened, tall), _open)
	var top: float = _doorway.end.y - tall
	return Rect2(_doorway.position.x + HINGE, top, wide, tall)


## How wide a drawing of the door is at a height: shut, it fills the doorway.
func _wide(part_name: String, tall: float) -> float:
	if part_name == RoomParts.DOOR_CLOSED:
		return _doorway.size.x - HINGE
	var sprite: Texture2D = RoomKit.art(part_name)
	var wide: float = tall * sprite.get_width() / sprite.get_height()
	return wide * (RoomKit.ROOM.half_open_wide if part_name == RoomParts.DOOR_HALF else 1.0)


## The light the door lets in, on the floor: warm, and worse as the village spoils.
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


## The two pins the notice hangs by.
func _draw_pins(to: RID) -> void:
	var wide: float = RoomKit.ROOM.pin_width
	for x: float in [_notice.position.x + wide * 0.8, _notice.end.x - wide * 0.8]:
		RoomKit.pin(to, Vector2(x, _notice.position.y + 2.0))
