class_name PropButton
extends Button
## A control that is a thing in a room (ADR 0044): the thing stands at its left, in a
## cubbyhole or on the shelf, and its words are on a riveted label at its right. Hovered or
## focused, the thing shows its open state, as a lid lifts or a curtain draws; a bell shows
## it while it is pressed. The focus also inks a gold edge round the thing's own shape.
## Off, the label is a spent one. Under reduced motion the state changes at once.

## How the thing changes: when the hand comes to it, or when it is pressed.
enum Opens { ON_HOVER, ON_PRESS }

## The label's words, at Standard.
const WORDS_SIZE: int = CommonsTheme.STYLE.button_size
## Where the button keeps the tween that opens its thing.
const OPEN_META: StringName = &"prop_button_open"

var _rest: Texture2D = null
var _opened: Texture2D = null
## The ring round the thing's shape in the state it has the focus in.
var _ring: Texture2D = null
var _opens: Opens = Opens.ON_HOVER
var _cubby: RoomBox = null
var _label: RoomBox = RoomBox.new(RoomParts.LABEL, RoomShadow.Kind.NONE)
var _label_off: RoomBox = RoomBox.new(RoomParts.LABEL_SPENT, RoomShadow.Kind.NONE)
var _hovered: bool = false
var _held: bool = false
## How far open the thing is shown, from 0 to 1.
var _open: float = 0.0
## What is drawn behind the words.
var _behind: Control = Control.new()


## The thing is shown at rest and opened, both parts' names; an empty name is a label with
## no thing. In a cubbyhole when cubby is set, standing on the shelf when not.
func _init(
	rest: String = "", opened: String = "", opens: Opens = Opens.ON_HOVER, cubby: bool = true
) -> void:
	theme_type_variation = CommonsTheme.GHOST
	_opens = opens
	if not rest.is_empty():
		_rest = RoomKit.art(rest)
		_opened = RoomKit.art(opened)
		_ring = RoomKit.art((rest if opens == Opens.ON_PRESS else opened) + RoomParts.EDGE)
	if cubby:
		_cubby = RoomBox.new(RoomParts.CUBBY, RoomShadow.Kind.NONE)
	for state: String in RoomKit.STATES + PackedStringArray(["focus"]):
		add_theme_stylebox_override(state, _margins())
	RoomKit.dark_words(self)
	BuyTicket.readable(self)
	_behind.show_behind_parent = true
	_behind.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_behind.draw.connect(_draw_behind)
	add_child(_behind)
	_behind.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	focus_entered.connect(_show_state)
	focus_exited.connect(_show_state)
	button_down.connect(_on_held.bind(true))
	button_up.connect(_on_held.bind(false))


## True while the thing shows its open state, or is on its way to it.
func shows_open() -> bool:
	if disabled or _rest == null:
		return false
	if _opens == Opens.ON_PRESS:
		return _held
	return _hovered or has_focus()


## How far open the thing is drawn, from 0 to 1, for tests.
func openness() -> float:
	return _open


## True while the label is the spent one, for tests.
func shows_spent() -> bool:
	return disabled


## Sets the words at a size in pixels, for a row that fits its labels down (ADR 0034).
func set_words_px(px: int) -> void:
	add_theme_font_size_override("font_size", px)


## The room the words stand in, as margins: the cubbyhole's boards, the thing, the label's
## own border.
func _margins() -> StyleBoxEmpty:
	var room: StoreRoom = RoomKit.ROOM
	var made: StyleBoxEmpty = StyleBoxEmpty.new()
	var boards: Vector4 = room.cubby_inset if _cubby != null else Vector4.ZERO
	made.content_margin_left = boards.x + _thing_wide() + room.label_inset.x
	made.content_margin_top = boards.y + room.label_inset.y
	made.content_margin_right = boards.z + room.label_inset.z
	made.content_margin_bottom = boards.w + room.label_inset.w
	return made


## The scale the thing is drawn at: the taller of its two states fills prop_height.
func _thing_scale() -> float:
	return RoomKit.ROOM.prop_height / maxf(_rest.get_height(), _opened.get_height())


## The width the thing takes, with its gap to the label.
func _thing_wide() -> float:
	if _rest == null:
		return 0.0
	var wide: float = maxf(_rest.get_width(), _opened.get_width()) * _thing_scale()
	return wide + RoomKit.ROOM.label_gap


func _on_hover(on: bool) -> void:
	_hovered = on
	if on and not disabled:
		Audio.fill(AudioEvents.MOTION_HOVER)
	_show_state()


func _on_held(on: bool) -> void:
	_held = on
	_show_state()


func _show_state() -> void:
	var to: float = 1.0 if shows_open() else 0.0
	_behind.queue_redraw()
	if UiMotion.reduced():
		_set_open(to)
		return
	var tween: Tween = UiMotion.hold(self, OPEN_META, create_tween())
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_method(_set_open, _open, to, RoomKit.ROOM.open_time)


func _set_open(share: float) -> void:
	_open = share
	_behind.queue_redraw()


func _draw_behind() -> void:
	var room: StoreRoom = RoomKit.ROOM
	var to: RID = _behind.get_canvas_item()
	var boards: Vector4 = Vector4.ZERO
	if _cubby != null:
		_cubby.draw(to, Rect2(Vector2.ZERO, size))
		boards = room.cubby_inset
	var tall: float = get_theme_font("font").get_height(get_theme_font_size("font_size"))
	tall += room.label_inset.y + room.label_inset.w
	var inside: float = size.y - boards.y - boards.w
	var left: float = boards.x + _thing_wide()
	var top: float = boards.y + maxf((inside - tall) / 2.0, 0.0)
	var plate: Rect2 = Rect2(left, top, size.x - boards.z - left, minf(tall, inside))
	(_label_off if disabled else _label).draw(to, plate)
	if _rest != null:
		_draw_thing(
			to, Vector2(boards.x + (_thing_wide() - room.label_gap) / 2.0, size.y - boards.w)
		)
	if has_focus():
		RoomEdge.trace(to, plate)


## Draws the thing with its foot's middle at a point: shut in the first half of its way
## open and opened in the second, giving a little as it changes.
func _draw_thing(to: RID, foot: Vector2) -> void:
	var opened: bool = _open > 0.5
	var shown: Texture2D = _opened if opened else _rest
	var give: float = 1.0 - RoomKit.ROOM.give * sin(_open * PI)
	var extent: Vector2 = shown.get_size() * _thing_scale() * Vector2(2.0 - give, give)
	var box: Rect2 = Rect2(foot - Vector2(extent.x / 2.0, extent.y), extent)
	RoomShadow.draw(to, box, RoomShadow.Kind.STANDS)
	shown.draw_rect(to, box, false)
	# The ring is of the state the thing has the focus in: opened, or for a bell at rest.
	if has_focus() and opened == (_opens == Opens.ON_HOVER):
		var grown: float = (_ring.get_width() - shown.get_width()) / 2.0 * _thing_scale()
		_ring.draw_rect(to, box.grow(grown), false, ScreenKit.GOLD)
