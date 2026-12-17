class_name NameSeal
extends Button
## One offered surname as a wooden name seal standing in the tray, its name on its paper face.
## Hover or focus lifts it a little with the gold glow behind it in its own shape; the seal
## whose name is on the register's line stands raised out of its compartment with a longer
## shadow. The seal is drawn sliced, so its rim keeps its width at any size.

## The surname this seal carries.
var surname: String = ""
## True while this is the surname on the register's line.
var picked: bool = false:
	set(value):
		picked = value
		_show_lift()
## When valid, lit.call() returns whether the glow shows, in place of hover and focus.
var lit: Callable = Callable():
	set(value):
		lit = value
		_glow.lit_by = value

var _layout: RegisterLayout = ArrivalDesk.LAYOUT
var _box: RoomBox = RoomBox.new(RoomParts.SEAL, RoomShadow.Kind.STANDS)
var _words: Label
var _glow: RoomGlow
## How far the seal stands raised now, in pixels.
var _lift: float = 0.0


func _init(offered: String) -> void:
	surname = offered
	accessibility_name = offered
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = _layout.seal_size
	for style: String in RoomKit.STATES + PackedStringArray(["focus"]):
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	var ink: Color = BowlGrime.faded(ScreenKit.TICKET_INK, BowlGrime.wear())
	_words = ScreenKit.label(offered, _layout.seal_name_size, ink)
	_words.autowrap_mode = TextServer.AUTOWRAP_OFF
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_words)
	_glow = RoomGlow.behind(self, _draw_shape)
	for signal_name: String in ["focus_entered", "focus_exited", "mouse_entered", "mouse_exited"]:
		connect(signal_name, _show_lift)
	resized.connect(_fit_words)


# A seal sized before it entered the tree is not told of its size again.
func _ready() -> void:
	_fit_words()


## The paper face the name is written on, in the seal's own pixels, at rest.
func face_rect() -> Rect2:
	var part: RoomPart = RoomKit.part(RoomParts.SEAL)
	var rim: Vector4 = part.slice * part.drawn
	return Rect2(Vector2.ZERO, size).grow_individual(-rim.x, -rim.y, -rim.z, -rim.w)


## The name's label, for tests.
func words() -> Label:
	return _words


## How far the seal stands raised now, in pixels.
func lift() -> float:
	return _lift


## The glow behind the seal.
func glow() -> RoomGlow:
	return _glow


func _show_lift() -> void:
	var touched: bool = has_focus() or is_hovered()
	_lift = _layout.seal_lift.y if picked else (_layout.seal_lift.x if touched else 0.0)
	_fit_words()
	queue_redraw()
	_glow.queue_redraw()


## Sets the name's size: the text size's, fitted down to fit the paper face, never under
## the standard size.
func _fit_words() -> void:
	var face: Rect2 = face_rect()
	var font: Font = _words.get_theme_font("font")
	var fits: Callable = func(tried: int) -> bool:
		var extent: Vector2 = font.get_string_size(surname, HORIZONTAL_ALIGNMENT_LEFT, -1, tried)
		return extent.x <= face.size.x and font.get_height(tried) <= face.size.y
	var px: int = TextSize.fit(_layout.seal_name_size, _layout.seal_name_size, fits)
	_words.add_theme_font_size_override("font_size", px)
	_words.position = face.position - Vector2(0.0, _lift)
	_words.size = face.size


func _draw() -> void:
	# The shadow stays on the compartment's floor and spreads as the seal rises.
	var raised: float = _lift / maxf(_layout.seal_lift.y, 1.0)
	RoomShadow.draw(get_canvas_item(), Rect2(Vector2.ZERO, size), RoomShadow.Kind.STANDS, raised)
	_box.draw_shape(get_canvas_item(), Rect2(Vector2(0.0, -_lift), size), Color.WHITE)


func _draw_shape(canvas_item: RID, offset: Vector2, color: Color) -> void:
	_box.draw_shape(canvas_item, Rect2(offset + Vector2(0.0, -_lift), size), color)
