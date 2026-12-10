class_name PropButton
extends Button
## A control that is a thing in a room (ADR 0044): the thing stands at its left, in a
## cubbyhole or on the shelf, and its words are on a riveted label at its right, the
## thing's paint and the label's as far from the cubbyhole's boards; on the desk (ADR 0046)
## the thing lies over its label. Hovered or focused, the thing shows its open state, as a
## lid lifts; a bell shows it while it is pressed, and a thing that is set down (a stamp, a
## mug) comes back to rest on the press. While the hand is on it or it has the focus, a
## soft gold glow stands behind the thing and its label, in their own shapes (RoomGlow); a
## press with the pointer leaves no focus behind it (PointerFocus), and a pointer left resting
## on it as it comes back on lights nothing until it moves (RestingHand).
## Off, the label is a spent one, but on the desk only its words fade to a refused ink.
## Used, a thing on the desk plays its own motion (mover, ThingMotion) beside the command,
## which never waits on it. Under reduced motion the state changes at once.

## How the thing changes: when the hand comes to it, or when it is pressed.
enum Opens { ON_HOVER, ON_PRESS }

## The label's words, at Standard.
const WORDS_SIZE: int = CommonsTheme.STYLE.button_size
## Where the button keeps the tween that opens its thing.
const OPEN_META: StringName = &"prop_button_open"
## How long the thing takes to change, in seconds.
var open_time: float = RoomKit.ROOM.open_time
## True for a thing that comes back to rest while pressed, as a stamp comes down on its pad.
var sets_down: bool = false
## Plays the thing's motion when it is used.
var mover: ThingMover = null
## On the desk, the room the thing stands in over its label, the same for every thing in
## a row so their labels lie on one line; 0 is the thing's own height.
var stand_tall: float = 0.0:
	set(value):
		stand_tall = value
		_take_margins()
		_behind.queue_redraw()
## Inks the thing's face as it is drawn, moved with it: inks.call(to: RID, box: Rect2,
## face: Texture2D, before: bool), before true while the face shown is the one it had
## before its last change, as a tile's faces carry their letters and pips. Empty for none.
var inks: Callable = Callable()
## On the desk, the gap between the thing's foot and its label.
var foot_gap: float = RoomKit.ROOM.label_gap
## Standing on the shelf, the least size of its label, so two plates can match; none at 0.
var plate_least: Vector2 = Vector2.ZERO:
	set(value):
		plate_least = value
		_take_margins()

var _rest: Texture2D = null
var _opened: Texture2D = null
var _opens: Opens = Opens.ON_HOVER
var _cubby: RoomBox = null
var _label: RoomBox = RoomBox.new(RoomParts.LABEL, RoomShadow.Kind.NONE)
var _label_off: RoomBox = RoomBox.new(RoomParts.LABEL_SPENT, RoomShadow.Kind.NONE)
var _under: bool = false
## The face shown before the last change of face, while a turn still shows it.
var _before: Texture2D = null
## Where the thing is in its motion.
var _pose: ThingPose = ThingPose.new()
var _hovered: bool = false
var _held: bool = false
## Whether the label last drawn was the spent one.
var _drawn_spent: bool = false
## Whether the button was off when its state was last shown.
var _shown_off: bool = false
## How far open the thing is shown, from 0 to 1.
var _open: float = 0.0
## How tall the taller of the thing's two states is drawn, in pixels.
var _thing_tall: float = RoomKit.ROOM.prop_height.x
## What is drawn behind the words: the cubbyhole's boards, the glow, then the label and thing.
var _boards: Control = Control.new()
var _behind: Control = Control.new()
var _glow: RoomGlow = null
## The room the words stand in, as margins, one box for every state: the cubbyhole's
## boards, the thing, the label's own border.
var _margins: StyleBoxEmpty = StyleBoxEmpty.new()


## The thing is shown at rest and opened, both parts' names; an empty name is a label with
## no thing. In a cubbyhole when cubby is set, standing on the shelf when not, and lying
## over its label when under is set.
func _init(
	rest: String = "",
	opened: String = "",
	opens: Opens = Opens.ON_HOVER,
	cubby: bool = true,
	under: bool = false
) -> void:
	theme_type_variation = CommonsTheme.GHOST
	# A slip over the row stands beside its piece, and not over these words.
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


# The engine redraws the button when it goes off or on, but not what is drawn behind it.
func _draw() -> void:
	if disabled != _shown_off:
		_show_state()


## True while the thing shows its open state, or is on its way to it.
func shows_open() -> bool:
	if disabled or _rest == null:
		return false
	if _opens == Opens.ON_PRESS:
		return _held
	return (_hovered or has_focus()) and not (sets_down and _held)


## Where the thing is drawn now, in this button's pixels, as its pose moves it; for tests.
func thing_rect() -> Rect2:
	if _rest == null:
		return Rect2()
	var box: Rect2 = _thing_box()
	return _pose.transform_in(box) * box


## True while the hand is on the thing.
func is_touched() -> bool:
	return _hovered


## How far open the thing is drawn, from 0 to 1, for tests.
func openness() -> float:
	return _open


## The glow behind the thing and its label, for tests.
func glow() -> RoomGlow:
	return _glow


## True while the label drawn is the spent one, for tests.
func shows_spent() -> bool:
	return _drawn_spent


## How tall the thing is drawn, in pixels, the taller of its two states; for tests.
func thing_tall() -> float:
	return _thing_tall


## How wide the thing at rest is for each pixel of its height: what it opens to may reach
## over its label's edge, as a lifted seal does.
func thing_shape() -> float:
	if _rest == null:
		return 0.0
	return _rest.get_width() / maxf(_rest.get_height(), _opened.get_height())


## Draws the thing at a height in pixels. Standing on the shelf it makes room for itself.
func set_thing_tall(tall: float) -> void:
	if is_equal_approx(tall, _thing_tall):
		return
	_thing_tall = tall
	if _cubby == null and not _under:
		custom_minimum_size.y = tall
	_take_margins()
	_behind.queue_redraw()


## How far the words are from their label's edge at the nearer side, in pixels, for tests.
func words_clear() -> float:
	var plate: Rect2 = plate_rect()
	var font: Font = get_theme_font("font")
	var px: int = get_theme_font_size("font_size")
	var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	return (plate.size.x - wide) / 2.0


## Shows another face at rest, as a tile turned over or a dish eaten from. The motion
## that goes with it shows the change; the face before stays for a turn to show. turned
## counts a turn to the same picture too. A thing with one picture keeps it under the hand.
func face(part_name: String, turned: bool = false) -> void:
	var shown: Texture2D = RoomKit.art(part_name)
	if shown == _rest and not turned:
		return
	_opened = shown if _opened == _rest else _opened
	_before = _rest
	_rest = shown
	_behind.queue_redraw()


## Plays the thing's motion once, as it is used.
func play(kind: ThingMotion.Kind) -> void:
	mover.play(kind)


## Holds the thing in its motion's end while on, as spectacles stay open, and lets go.
func hold(kind: ThingMotion.Kind, on: bool) -> void:
	mover.hold(kind, on)


## The face the thing rests with, for tests.
func rest_face() -> Texture2D:
	return _rest


## The face the thing is drawn with now, under the hand or mid-motion, for tests.
func drawn_face() -> Texture2D:
	return _posed()


## Where the thing is in its motion, for tests.
func pose() -> ThingPose:
	return _pose


func _take_margins() -> void:
	var room: StoreRoom = RoomKit.ROOM
	if _under:
		_take_margins_under()
		return
	var boards: Vector4 = Cubby.boards(_cubby, self, false)
	# One change of the theme for the four margins, not one for each.
	begin_bulk_theme_override()
	_margins.content_margin_left = boards.x + _thing_wide() + room.label_inset.x
	_margins.content_margin_top = boards.y + room.label_inset.y
	_margins.content_margin_right = boards.z + room.label_inset.z
	_margins.content_margin_bottom = boards.w + room.label_inset.w
	end_bulk_theme_override()
	if plate_least != Vector2.ZERO:
		var across: float = boards.x + _thing_wide() + boards.z + plate_least.x
		var thing: float = _thing_tall if _rest != null else 0.0
		custom_minimum_size = Vector2(across, maxf(plate_least.y + boards.y + boards.w, thing))


## Margins for a thing over its label: the words stand on the label, as wide as the thing.
func _take_margins_under() -> void:
	var room: StoreRoom = RoomKit.ROOM
	begin_bulk_theme_override()
	_margins.content_margin_left = room.label_inset.x
	_margins.content_margin_top = _stand() + foot_gap + room.label_inset.y
	_margins.content_margin_right = room.label_inset.z
	_margins.content_margin_bottom = room.label_inset.w
	end_bulk_theme_override()
	custom_minimum_size.x = _thing_tall * thing_shape() if _rest != null else 0.0


## Where the label's plate lies, in the button's own pixels.
func plate_rect() -> Rect2:
	var room: StoreRoom = RoomKit.ROOM
	if _under:
		var under: float = _stand() + foot_gap
		return Rect2(0.0, under, size.x, maxf(size.y - under, 0.0))
	var boards: Vector4 = Cubby.boards(_cubby, self, true)
	var tall: float = get_theme_font("font").get_height(get_theme_font_size("font_size"))
	tall = maxf(tall + room.label_inset.y + room.label_inset.w, plate_least.y)
	var inside: float = size.y - boards.y - boards.w
	var left: float = boards.x + _thing_wide()
	var top: float = boards.y + maxf((inside - tall) / 2.0, 0.0)
	var made: Rect2 = Rect2(left, top, size.x - boards.z - left, minf(tall, inside))
	if _cubby != null and made.size.x > 0.0:
		made.size.x += made.end.x - _label.painted_rect(made).end.x
	return made


## The room the thing stands in over its label's gap: the row's, or its own height.
func _stand() -> float:
	return maxf(stand_tall, _thing_tall)


## The scale the thing is drawn at: the taller of its two states fills its height.
func _thing_scale() -> float:
	return _thing_tall / maxf(_rest.get_height(), _opened.get_height())


## The width the thing takes, with its gap to the label.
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
	var to: float = 1.0 if shows_open() else 0.0
	_behind.queue_redraw()
	_glow.queue_redraw()
	if UiMotion.reduced():
		_set_open(to)
		return
	var tween: Tween = UiMotion.hold(self, OPEN_META, create_tween())
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_method(_set_open, _open, to, open_time)


func _take_pose(made: ThingPose) -> void:
	var turned: bool = made.face != _pose.face
	_pose = made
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
	var to: RID = _behind.get_canvas_item()
	_drawn_spent = disabled and not _under
	var plate: Rect2 = plate_rect()
	plate.position.y += _pose.jolt
	(_label_off if _drawn_spent else _label).draw(to, plate)
	if _rest != null:
		var box: Rect2 = _thing_box()
		RoomShadow.draw(to, box, RoomShadow.Kind.STANDS)
		RenderingServer.canvas_item_add_set_transform(to, _pose.transform_in(box))
		_posed().draw_rect(to, box, false)
		if inks.is_valid():
			inks.call(to, box, _posed(), _pose.face == ThingPose.Face.BEFORE)
		RenderingServer.canvas_item_add_set_transform(to, Transform2D.IDENTITY)
		if _pose.flecks >= 0.0:
			ThingPose.draw_flecks(to, box, _pose.flecks)


## The thing and its label in their own shapes, moved by offset, for the glow.
func _draw_shape(to: RID, offset: Vector2, strength: Color) -> void:
	var plate: Rect2 = plate_rect()
	_label.draw_shape(to, Rect2(plate.position + offset, plate.size), strength)
	if _rest != null:
		var box: Rect2 = _thing_box()
		_posed().draw_rect(to, Rect2(box.position + offset, box.size), false, strength)


## The thing as it is drawn now: shut in the first half of its way open, opened in the second.
func _shown() -> Texture2D:
	return _opened if _open > 0.5 else _rest


## The face the pose asks for.
func _posed() -> Texture2D:
	match _pose.face:
		ThingPose.Face.REST:
			return _rest
		ThingPose.Face.OPEN:
			return _opened
		ThingPose.Face.BEFORE:
			return _before if _before != null else _rest
	return _shown()


## Where the thing stands, its foot's left end on the floor or shelf, giving as it changes.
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
