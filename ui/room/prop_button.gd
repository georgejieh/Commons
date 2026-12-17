class_name PropButton
extends Button
## A button shown as a prop with a text label: the prop stands at the left in a cubbyhole or
## on the shelf, or on the desk lies over its label. The prop shows an open state on hover,
## focus or press, with a gold glow behind the prop and label (RoomGlow). When disabled the
## label becomes a spent one. A used desk prop plays its own motion (ThingMotion) without
## delaying the command. Under reduced motion state changes are immediate.

## When the prop changes state: on hover or focus, or only while pressed.
enum Opens { ON_HOVER, ON_PRESS }

## Font size of the label at the standard text size.
const WORDS_SIZE: int = CommonsTheme.STYLE.button_size
## Metadata key holding the tween that opens the prop.
const OPEN_META: StringName = &"prop_button_open"
## Duration of the open and close change, in seconds.
var open_time: float = RoomKit.ROOM.open_time
## True for a prop that returns to rest while pressed, such as a stamp coming down.
var sets_down: bool = false
## Plays the prop's motion when it is used.
var mover: ThingMover = null
## On the desk, height reserved for the prop above its label; shared by a row so labels align.
## 0 uses the prop's own height.
var stand_tall: float = 0.0:
	set(value):
		stand_tall = value
		_take_margins()
		_behind.queue_redraw()
## Optional callback that draws ink on the prop's face, with the face's transform applied:
## inks.call(canvas_item: RID, box: Rect2, face: Texture2D, before: bool), where `before`
## is true while the face shown is the one before the last change.
var inks: Callable = Callable()
## On the desk, the gap between the prop's foot and its label.
var foot_gap: float = RoomKit.ROOM.label_gap
## On the shelf, the minimum label size, so two plates can match; zero for none.
var plate_least: Vector2 = Vector2.ZERO:
	set(value):
		plate_least = value
		_take_margins()
## True to show the prop open whatever the pointer does, until set false again.
var kept_open: bool = false:
	set(value):
		kept_open = value
		_show_state()
## True to leave the prop's picture out while something else draws the prop elsewhere.
var thing_away: bool = false:
	set(value):
		thing_away = value
		_behind.queue_redraw()

var _rest: Texture2D = null
var _opened: Texture2D = null
var _opens: Opens = Opens.ON_HOVER
var _cubby: RoomBox = null
var _label: RoomBox = RoomBox.new(RoomParts.LABEL, RoomShadow.Kind.NONE)
var _label_off: RoomBox = RoomBox.new(RoomParts.LABEL_SPENT, RoomShadow.Kind.NONE)
var _under: bool = false
## The face shown before the last face change, while a turn animation still shows it.
var _before: Texture2D = null
## Current pose of the prop in its motion.
var _pose: ThingPose = ThingPose.new()
var _hovered: bool = false
var _held: bool = false
## Whether the label last drawn was the spent one.
var _drawn_spent: bool = false
## Whether the button was disabled when its state was last shown.
var _shown_off: bool = false
## How far open the prop is shown, from 0 to 1.
var _open: float = 0.0
## Height at which the taller of the prop's two states is drawn, in pixels.
var _thing_tall: float = RoomKit.ROOM.prop_height.x
## Layers drawn behind the text: the cubbyhole boards, then the glow, label and prop.
var _boards: Control = Control.new()
var _behind: Control = Control.new()
var _glow: RoomGlow = null
## Content margins reserving room for the cubbyhole, prop and label border, shared by all states.
var _margins: StyleBoxEmpty = StyleBoxEmpty.new()


## `rest` and `opened` are the part names of the prop's two states; empty names make a
## label with no prop. The prop sits in a cubbyhole when `cubby` is true, otherwise on the
## shelf, and lies over its label when `under` is true.
func _init(
	rest: String = "",
	opened: String = "",
	opens: Opens = Opens.ON_HOVER,
	cubby: bool = true,
	under: bool = false
) -> void:
	theme_type_variation = CommonsTheme.GHOST
	# Keeps slips over the row from covering the label text.
	add_to_group(SlipPlacer.KEEP_CLEAR)
	_opens = opens
	_under = under
	if not rest.is_empty():
		_rest = RoomKit.art(rest)
		_opened = RoomKit.art(opened)
	if cubby:
		_cubby = RoomBox.new(RoomParts.CUBBY, RoomShadow.Kind.NONE)
	for state: String in RoomKit.STATES + PackedStringArray(["focus"]):
		add_theme_stylebox_override(state, _margins)
	_take_margins()
	RoomKit.dark_words(self)
	BuyTicket.readable(self)
	_boards.draw.connect(_draw_boards)
	_behind.draw.connect(_draw_behind)
	for layer: Control in [_boards, _behind]:
		layer.show_behind_parent = true
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glow = RoomGlow.behind(self, _draw_shape, 1)
	mover = ThingMover.new(self, _take_pose)
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	focus_entered.connect(_show_state)
	focus_exited.connect(_show_state)
	button_down.connect(_on_held.bind(true))
	button_up.connect(_on_held.bind(false))
	gui_input.connect(PointerFocus.drop.bind(self))
	RestingHand.new(self)


# The engine redraws the button on enable and disable, but not the layers behind it.
func _draw() -> void:
	if disabled != _shown_off:
		_show_state()


## True while the prop shows its open state or is moving toward it.
func shows_open() -> bool:
	if disabled or _rest == null:
		return false
	if kept_open or _opens == Opens.ON_PRESS:
		return kept_open or _held
	return (_hovered or has_focus()) and not (sets_down and _held)


## Rectangle where the prop is drawn now, in this button's pixels, including its pose.
func thing_rect() -> Rect2:
	if _rest == null:
		return Rect2()
	var box: Rect2 = _thing_box()
	return _pose.transform_in(box) * box


## True while the pointer is on the button.
func is_touched() -> bool:
	return _hovered


## How far open the prop is drawn, from 0 to 1.
func openness() -> float:
	return _open


## The glow behind the prop and label.
func glow() -> RoomGlow:
	return _glow


## True while the spent label is drawn.
func shows_spent() -> bool:
	return _drawn_spent


## Height at which the prop is drawn, in pixels: the taller of its two states.
func thing_tall() -> float:
	return _thing_tall


## Width of the prop at rest per pixel of height; its open state may extend past the label's
## edge.
func thing_shape() -> float:
	if _rest == null:
		return 0.0
	return _rest.get_width() / maxf(_rest.get_height(), _opened.get_height())


## Draws the prop at `height` pixels. On the shelf the button grows to fit it.
func set_thing_tall(height: float) -> void:
	if is_equal_approx(height, _thing_tall):
		return
	_thing_tall = height
	if _cubby == null and not _under:
		custom_minimum_size.y = height
	_take_margins()
	_behind.queue_redraw()


## Space between the label text and the label's edge on each side, in pixels.
func words_clear() -> float:
	var plate: Rect2 = plate_rect()
	var font: Font = get_theme_font("font")
	var px: int = get_theme_font_size("font_size")
	var text_width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	return (plate.size.x - text_width) / 2.0


## Switches the prop's resting face to part `part_name`, keeping the previous face for a
## turn animation. A change to the same picture is ignored unless `turned` is true.
func face(part_name: String, turned: bool = false) -> void:
	var new_face: Texture2D = RoomKit.art(part_name)
	if new_face == _rest and not turned:
		return
	_opened = new_face if _opened == _rest else _opened
	_before = _rest
	_rest = new_face
	_behind.queue_redraw()


## Plays the prop's motion once.
func play(kind: ThingMotion.Kind) -> void:
	mover.play(kind)


## Holds the prop at the end of its motion while `on` is true, then releases it.
func hold(kind: ThingMotion.Kind, on: bool) -> void:
	mover.hold(kind, on)


## The face the prop rests with.
func rest_face() -> Texture2D:
	return _rest


## The face the prop is drawn with now, including hover and motion.
func drawn_face() -> Texture2D:
	return _posed()


## The prop's current pose.
func pose() -> ThingPose:
	return _pose


func _take_margins() -> void:
	var room: StoreRoom = RoomKit.ROOM
	if _under:
		_take_margins_under()
		return
	var boards: Vector4 = Cubby.boards(_cubby, self, false)
	# Batch the four margin changes into one theme update.
	begin_bulk_theme_override()
	_margins.content_margin_left = boards.x + _thing_wide() + room.label_inset.x
	_margins.content_margin_top = boards.y + room.label_inset.y
	_margins.content_margin_right = boards.z + room.label_inset.z
	_margins.content_margin_bottom = boards.w + room.label_inset.w
	end_bulk_theme_override()
	if plate_least != Vector2.ZERO:
		var plate_width: float = boards.x + _thing_wide() + boards.z + plate_least.x
		var prop_height: float = _thing_tall if _rest != null else 0.0
		custom_minimum_size = Vector2(
			plate_width, maxf(plate_least.y + boards.y + boards.w, prop_height)
		)


## Margins for a prop over its label: the label is as wide as the prop.
func _take_margins_under() -> void:
	var room: StoreRoom = RoomKit.ROOM
	begin_bulk_theme_override()
	_margins.content_margin_left = room.label_inset.x
	_margins.content_margin_top = _stand() + foot_gap + room.label_inset.y
	_margins.content_margin_right = room.label_inset.z
	_margins.content_margin_bottom = room.label_inset.w
	end_bulk_theme_override()
	custom_minimum_size.x = _thing_tall * thing_shape() if _rest != null else 0.0


## Rectangle of the label plate, in the button's own pixels.
func plate_rect() -> Rect2:
	var room: StoreRoom = RoomKit.ROOM
	if _under:
		var label_top: float = _stand() + foot_gap
		return Rect2(0.0, label_top, size.x, maxf(size.y - label_top, 0.0))
	var boards: Vector4 = Cubby.boards(_cubby, self, true)
	var label_height: float = get_theme_font("font").get_height(get_theme_font_size("font_size"))
	label_height = maxf(label_height + room.label_inset.y + room.label_inset.w, plate_least.y)
	var inside: float = size.y - boards.y - boards.w
	var left_edge: float = boards.x + _thing_wide()
	var top: float = boards.y + maxf((inside - label_height) / 2.0, 0.0)
	var rect: Rect2 = Rect2(
		left_edge, top, size.x - boards.z - left_edge, minf(label_height, inside)
	)
	if _cubby != null and rect.size.x > 0.0:
		rect.size.x += rect.end.x - _label.painted_rect(rect).end.x
	return rect


## Height reserved for the prop above its label: the row's, or the prop's own height.
func _stand() -> float:
	return maxf(stand_tall, _thing_tall)


## Scale the prop is drawn at, so the taller of its two states fills its height.
func _thing_scale() -> float:
	return _thing_tall / maxf(_rest.get_height(), _opened.get_height())


## Width of the prop plus its gap to the label.
func _thing_wide() -> float:
	if _rest == null:
		return 0.0
	return _thing_tall * thing_shape() + RoomKit.ROOM.label_gap


func _on_hover(on: bool) -> void:
	_hovered = on
	if on and not disabled:
		Audio.fill(AudioEvents.MOTION_HOVER)
	_show_state()


func _on_held(on: bool) -> void:
	_held = on
	_show_state()


func _show_state() -> void:
	_shown_off = disabled
	var target: float = 1.0 if shows_open() else 0.0
	_behind.queue_redraw()
	_glow.queue_redraw()
	if UiMotion.reduced():
		_set_open(target)
		return
	var tween: Tween = UiMotion.hold(self, OPEN_META, create_tween())
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_method(_set_open, _open, target, open_time)


func _take_pose(new_pose: ThingPose) -> void:
	var turned: bool = new_pose.face != _pose.face
	_pose = new_pose
	_behind.queue_redraw()
	if turned:
		_glow.queue_redraw()


func _set_open(share: float) -> void:
	_open = share
	_behind.queue_redraw()
	_glow.queue_redraw()


func _draw_boards() -> void:
	if _cubby != null:
		_cubby.draw(_boards.get_canvas_item(), Rect2(Vector2.ZERO, size))


func _draw_behind() -> void:
	var canvas_item: RID = _behind.get_canvas_item()
	_drawn_spent = disabled and not _under
	var plate: Rect2 = plate_rect()
	plate.position.y += _pose.jolt
	(_label_off if _drawn_spent else _label).draw(canvas_item, plate)
	if _rest != null and not thing_away:
		var box: Rect2 = _thing_box()
		RoomShadow.draw(canvas_item, box, RoomShadow.Kind.STANDS)
		RenderingServer.canvas_item_add_set_transform(canvas_item, _pose.transform_in(box))
		_posed().draw_rect(canvas_item, box, false)
		if inks.is_valid():
			inks.call(canvas_item, box, _posed(), _pose.face == ThingPose.Face.BEFORE)
		RenderingServer.canvas_item_add_set_transform(canvas_item, Transform2D.IDENTITY)
		if _pose.flecks >= 0.0:
			ThingPose.draw_flecks(canvas_item, box, _pose.flecks)


## Draws the prop and label shapes shifted by `offset`, in `color`, for the glow.
func _draw_shape(canvas_item: RID, offset: Vector2, color: Color) -> void:
	var plate: Rect2 = plate_rect()
	_label.draw_shape(canvas_item, Rect2(plate.position + offset, plate.size), color)
	if _rest != null:
		var box: Rect2 = _thing_box()
		_posed().draw_rect(canvas_item, Rect2(box.position + offset, box.size), false, color)


## The face the pose asks for, or with no pose the open face once more than half open.
func _posed() -> Texture2D:
	match _pose.face:
		ThingPose.Face.REST:
			return _rest
		ThingPose.Face.OPEN:
			return _opened
		ThingPose.Face.BEFORE:
			return _before if _before != null else _rest
	return _opened if _open > 0.5 else _rest


## Rectangle of the prop, with its foot on the floor or shelf, squashing as it opens.
func _thing_box() -> Rect2:
	var boards: Vector4 = Cubby.boards(_cubby, self, true)
	var foot: Vector2 = Vector2(boards.x, size.y - boards.w)
	var give: float = 1.0 - RoomKit.ROOM.give * sin(_open * PI)
	var extent: Vector2 = _posed().get_size() * _thing_scale() * Vector2(2.0 - give, give)
	if _under:
		return Rect2(Vector2((size.x - extent.x) / 2.0, _stand() - extent.y), extent)
	if _cubby != null:
		foot.x -= ArtSilhouette.used(_rest).position.x * _thing_scale()
	return Rect2(foot - Vector2(0.0, extent.y), extent)
