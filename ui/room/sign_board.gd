class_name SignBoard
extends Button
## A control that is an arrow board nailed to a signpost (ADR 0044): a painted plank drawn
## to the height it is given and as long as its words need, its nails and its point at
## their own size. Its words stand in the clear wood between the nails and the point. It
## swings once on its nails when the hand comes to it, darkens while pressed, and the focus
## inks a gold edge round its own arrow shape.

## The plank's sprite: how far along it its nails are, where its clear wood starts and how
## long its point is, each as a multiple of its height, and the clear wood at each end of
## its words, in pixels.
var _nail: float
var _blunt: float
var _point: float
var _inset: float
## The words keep to the clear wood: one box for every state.
var _styles: Array[RoomBox] = []


## A board cut from part_name, one of RoomParts.PLANKS, that says words. shape is the
## plank's nails, clear wood and point, as multiples of its height; inset is the clear wood
## at each end of the words; swing is how far it swings, in degrees.
func _init(part_name: String, words: String, shape: Vector3, inset: float, swing: float) -> void:
	text = words
	theme_type_variation = CommonsTheme.GHOST
	_nail = shape.x
	_blunt = shape.y
	_point = shape.z
	_inset = inset
	for state: String in RoomKit.STATES:
		var box: RoomBox = RoomBox.new(part_name, RoomShadow.Kind.NONE)
		if state == "pressed" or state == "hover_pressed":
			box.ink = Color.WHITE.darkened(CommonsTheme.PRESS_DARKEN)
		add_theme_stylebox_override(state, box)
		_styles.append(box)
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	RoomKit.dark_words(self)
	RoomAnswer.swings(self, self, Vector2.ZERO, swing)
	resized.connect(_on_resized)


## How wide the board must be at a height for its words.
func width_for(tall: float) -> float:
	var font: Font = get_theme_font("font")
	var px: int = get_theme_font_size("font_size")
	var words: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	return ceilf((_blunt + _point) * tall + words + 2.0 * _inset)


## How far along the board its nails are at a height: where its post stands behind it.
func nail_at(tall: float) -> float:
	return _nail * tall


## The clear wood the words stand in, in this button's own pixels, for tests.
func clear_wood() -> Rect2:
	var left: float = _blunt * size.y
	return Rect2(left, 0.0, size.x - _point * size.y - left, size.y)


## The board's own arrow shape, as shares of its box.
func outline() -> PackedVector2Array:
	var base: float = 1.0 - _point * size.y / maxf(size.x, 1.0)
	return [Vector2.ZERO, Vector2(base, 0.0), Vector2(1.0, 0.5), Vector2(base, 1.0), Vector2.DOWN]


# The words' room and the nails the board swings on keep to its size.
func _on_resized() -> void:
	begin_bulk_theme_override()
	for box: RoomBox in _styles:
		box.content_margin_left = _blunt * size.y + _inset
		box.content_margin_right = _point * size.y + _inset
	end_bulk_theme_override()
	pivot_offset_ratio = Vector2(nail_at(size.y) / maxf(size.x, 1.0), 0.5)


func _draw() -> void:
	if has_focus():
		RoomEdge.trace(get_canvas_item(), Rect2(Vector2.ZERO, size), outline())
