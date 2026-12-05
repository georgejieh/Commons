class_name HouseholdNotice
extends PanelContainer
## "Household under review" as the brigade stamped it (ADR 0046): a slip of paper under
## the desk glass with the words in a rubber stamp's red frame, set a little askew. Its
## words keep to one line in a fixed box: they fit down, never under their Standard size.

## The red rule of the stamp, in pixels.
const STAMP_RULE: int = 3
## How far the stamp is turned, in degrees.
const STAMP_TURN: float = -2.0
## Room round the words inside the stamp's frame: across, down.
const STAMP_PAD: Vector2i = Vector2i(12, 8)


## The slip, as wide as wide, its words at base at Standard.
func _init(base: int, wide: float) -> void:
	add_theme_stylebox_override(
		"panel", RoomBox.new(RoomParts.STRIP, RoomShadow.Kind.NONE, RoomKit.ROOM.label_inset)
	)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stamp: PanelContainer = PanelContainer.new()
	var frame: StyleBoxFlat = StyleBoxFlat.new()
	frame.draw_center = false
	frame.border_color = ScreenKit.SEAL
	frame.set_border_width_all(STAMP_RULE)
	frame.content_margin_left = STAMP_PAD.x
	frame.content_margin_right = STAMP_PAD.x
	frame.content_margin_top = STAMP_PAD.y
	frame.content_margin_bottom = STAMP_PAD.y
	stamp.add_theme_stylebox_override("panel", frame)
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.rotation_degrees = STAMP_TURN
	stamp.resized.connect(func() -> void: stamp.pivot_offset = stamp.size / 2.0)
	var words: Label = Label.new()
	words.text = tr("dread.poster").to_upper()
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	words.add_theme_color_override("font_color", ScreenKit.SEAL)
	stamp.add_child(words)
	add_child(stamp)
	var font: Font = ScreenKit.DISPLAY_BOLD
	var edges: float = get_theme_stylebox("panel").get_minimum_size().x
	var room: float = wide - edges - frame.get_minimum_size().x
	var fits: Callable = func(font_size: int) -> bool:
		return font.get_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= room
	words.add_theme_font_size_override("font_size", TextSize.fit(base, base, fits))
