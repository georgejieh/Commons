class_name RoomKit
extends RefCounted
## Shared helpers for building room pages: painted parts, room numbers, price tags, pins and
## word sizing.

## Layout and motion numbers of the store's room.
const ROOM: StoreRoom = preload("res://data/ui/store_room.tres")
## Button theme states that each get their own style.
const STATES: PackedStringArray = ["normal", "hover", "pressed", "hover_pressed", "disabled"]


## The part named `part_name`, one of RoomParts' constants.
static func part(part_name: String) -> RoomPart:
	return ScreenKit.ART.room.parts[part_name]


## The part's sprite at the current corruption stage.
static func art(part_name: String) -> Texture2D:
	return ArtStages.part(part(part_name).path)


## A picture of the part, `height` pixels tall at its own aspect ratio, ignoring clicks.
static func thing(part_name: String, height: float) -> TextureRect:
	var picture: TextureRect = TextureRect.new()
	picture.texture = art(part_name)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shape: Vector2 = picture.texture.get_size()
	picture.custom_minimum_size = Vector2(height * shape.x / shape.y, height)
	return picture


## A panel styled with the part, with content `inset` as left, top, right and bottom.
static func panel(part_name: String, shade: RoomShadow.Kind, inset: Vector4) -> PanelContainer:
	var panel_container: PanelContainer = PanelContainer.new()
	panel_container.add_theme_stylebox_override("panel", RoomBox.new(part_name, shade, inset))
	return panel_container


## A clipboard panel hanging on the wall, with its clip over the board.
static func clipboard() -> PanelContainer:
	var board_panel: PanelContainer = PanelContainer.new()
	var board: RoomBox = RoomBox.new(
		RoomParts.CLIPBOARD, RoomShadow.Kind.HANGS, ROOM.clipboard_inset
	)
	board.clipped = true
	board_panel.add_theme_stylebox_override("panel", board)
	return board_panel


## Paper colour for code-drawn parts, aged by the stage to match the painted papers.
static func paper() -> Color:
	var wear_level: float = inverse_lerp(BowlGrime.BASE_WEAR, 1.0, BowlGrime.wear())
	return ROOM.paper_clean.lerp(ROOM.paper_worn, wear_level)


## An inset equal on every side.
static func even(inset: float) -> Vector4:
	return Vector4(inset, inset, inset, inset)


## A price tag button: green normally, a spent tag when disabled, with dark text, a glow
## round its shape on hover or focus, and a swing on hover. `inset` is the content inset;
## left and right are added to the tag face (ROOM.tag_face) so the text is centred on it.
## BuyTicket sets the text.
static func tag_button(inset: Vector4 = ROOM.tag_inset) -> Button:
	var button: Button = Button.new()
	button.theme_type_variation = CommonsTheme.COUPON
	var boxes: Array[RoomBox] = []
	for state: String in STATES:
		var is_spent: bool = state == "disabled"
		var part_name: String = RoomParts.TAG_SPENT if is_spent else RoomParts.TAG
		var box: RoomBox = RoomBox.new(part_name, RoomShadow.Kind.HANGS, inset)
		if state == "pressed" or state == "hover_pressed":
			box.ink = Color.WHITE.darkened(CommonsTheme.PRESS_DARKEN)
		button.add_theme_stylebox_override(state, box)
		boxes.append(box)
	var on_face: Callable = func() -> void:
		var height: float = button.size.y if button.size.y > 0.0 else button.get_minimum_size().y
		for box: RoomBox in boxes:
			box.content_margin_left = roundf(ROOM.tag_face.x * height + inset.x)
			box.content_margin_right = roundf(ROOM.tag_face.y * height + inset.z)
	on_face.call()
	button.resized.connect(on_face)
	# The glow replaces the focus ring, which would draw a box round the tag.
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var tag: RoomBox = RoomBox.new(RoomParts.TAG, RoomShadow.Kind.NONE, inset)
	var tag_shape: Callable = func(canvas_item: RID, offset: Vector2, color: Color) -> void:
		tag.draw_shape(canvas_item, Rect2(offset, button.size), color)
	RoomGlow.behind(button, tag_shape)
	dark_words(button)
	BuyTicket.readable(button)
	RoomAnswer.swings_tag(button, button)
	return button


## Styles `label` as a scrap of paper under a pin, for a heading on cork or on the wall.
static func on_scrap(label: Label) -> Label:
	var ground: StyleBoxFlat = StyleBoxFlat.new()
	ground.bg_color = paper()
	ground.border_color = Color(ScreenKit.PAPER_EDGE, 0.5)
	ground.set_border_width_all(1)
	ground.content_margin_left = ROOM.scrap_inset.x
	ground.content_margin_right = ROOM.scrap_inset.x
	ground.content_margin_top = ROOM.scrap_inset.y
	ground.content_margin_bottom = ROOM.scrap_inset.y
	label.add_theme_stylebox_override("normal", ground)
	label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var pinned: Callable = func() -> void:
		pin(label.get_canvas_item(), Vector2(label.size.x / 2.0, 0.0))
	label.draw.connect(pinned)
	return label


## Draws a drawing pin head on `canvas_item`, centred at `at`, `width` pixels wide.
static func pin(canvas_item: RID, at: Vector2, width: float = ROOM.pin_width) -> void:
	var head: Texture2D = art(RoomParts.PIN)
	var extent: Vector2 = Vector2(width, 0.0)
	extent.y = extent.x * head.get_height() / head.get_width()
	head.draw_rect(canvas_item, Rect2(at - extent / 2.0, extent), false)


## Sets the font size of `words` (labels and buttons of one row) to `base` at the chosen text
## size.
static func set_words(words: Array[Control], base: int) -> void:
	for word_control: Control in words:
		word_control.add_theme_font_size_override("font_size", TextSize.px(base))
		# A label only tells its parents its new size next frame, and fitting measures now.
		word_control.update_minimum_size()


## Shrinks `words` together a pixel at a time until `fits` returns true, never below the
## standard size for `base`.
static func shrink_words(words: Array[Control], base: int, fits: Callable) -> void:
	while not bool(fits.call()) and step_down(words, base):
		pass


## Shrinks `words` by a pixel, not below the standard size for `base`. Returns false when
## none could shrink.
static func step_down(words: Array[Control], base: int) -> bool:
	var stepped: bool = false
	for word_control: Control in words:
		var previous_size: int = word_control.get_theme_font_size("font_size")
		var new_size: int = maxi(previous_size - 1, TextSize.least(base))
		stepped = stepped or new_size < previous_size
		word_control.add_theme_font_size_override("font_size", new_size)
		word_control.update_minimum_size()
	return stepped


## A copy of `face` with `bare` (top, bottom) pixels of empty line spacing removed, for large
## words placed close to another line or an edge.
static func trimmed(face: FontVariation, bare: Vector2i) -> FontVariation:
	var result: FontVariation = face.duplicate()
	result.spacing_top = -bare.x
	result.spacing_bottom = -bare.y
	return result


## Gives `button`'s text dark ink in every state except disabled, for text on paper.
static func dark_words(button: Button) -> void:
	for state: String in ["", "_hover", "_pressed", "_hover_pressed", "_focus"]:
		button.add_theme_color_override("font%s_color" % state, ScreenKit.INK)
