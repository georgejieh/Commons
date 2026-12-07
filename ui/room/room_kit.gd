class_name RoomKit
extends RefCounted
## What every piece of a page built as a room is made with (ADR 0044): the painted parts
## at the stage the art shows, the numbers of the room, and the price tag that hangs from
## whatever is for sale.

## Where things are in the store's room, and how they move.
const ROOM: StoreRoom = preload("res://data/ui/store_room.tres")
## The states of a button, each with a style of its own.
const STATES: PackedStringArray = ["normal", "hover", "pressed", "hover_pressed", "disabled"]


## A part by its name, one of RoomParts' constants.
static func part(part_name: String) -> RoomPart:
	return ScreenKit.ART.room.parts[part_name]


## A part's sprite at the corruption stage the art shows.
static func art(part_name: String) -> Texture2D:
	return ArtStages.part(part(part_name).path)


## A thing of the room as a picture, as tall as tall at its own shape, taking no clicks.
static func thing(part_name: String, tall: float) -> TextureRect:
	var made: TextureRect = TextureRect.new()
	made.texture = art(part_name)
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shape: Vector2 = made.texture.get_size()
	made.custom_minimum_size = Vector2(tall * shape.x / shape.y, tall)
	return made


## A panel made of a part, with inset clear inside it: left, top, right and bottom.
static func panel(part_name: String, shade: RoomShadow.Kind, inset: Vector4) -> PanelContainer:
	var made: PanelContainer = PanelContainer.new()
	made.add_theme_stylebox_override("panel", RoomBox.new(part_name, shade, inset))
	return made


## A clipboard that hangs on the wall, its clip over its board, for a paper of its own.
static func clipboard() -> PanelContainer:
	var made: PanelContainer = PanelContainer.new()
	var board: RoomBox = RoomBox.new(
		RoomParts.CLIPBOARD, RoomShadow.Kind.HANGS, ROOM.clipboard_inset
	)
	board.clipped = true
	made.add_theme_stylebox_override("panel", board)
	return made


## The paper of what is drawn in code in the room, as the stage has aged it: the painted
## papers' own cream, so drawn and painted read as one.
static func paper() -> Color:
	var worn: float = inverse_lerp(BowlGrime.BASE_WEAR, 1.0, BowlGrime.wear())
	return ROOM.paper_clean.lerp(ROOM.paper_worn, worn)


## An inset the same at every side.
static func even(inset: float) -> Vector4:
	return Vector4(inset, inset, inset, inset)


## A price tag on its string: green while it buys, a spent one while it is off, its words
## in dark ink, and a gold glow round its own shape while the hand is on it or it has the
## focus. It swings when the hand comes to it. inset is clear inside it: left and right
## beyond its face (ROOM.tag_face), so its words stand in the face's middle at its height,
## top and bottom. BuyTicket writes what it says.
static func tag_button(inset: Vector4 = ROOM.tag_inset) -> Button:
	var button: Button = Button.new()
	button.theme_type_variation = CommonsTheme.COUPON
	var boxes: Array[RoomBox] = []
	for state: String in STATES:
		var spent: bool = state == "disabled"
		var shown: String = RoomParts.TAG_SPENT if spent else RoomParts.TAG
		var box: RoomBox = RoomBox.new(shown, RoomShadow.Kind.HANGS, inset)
		if state == "pressed" or state == "hover_pressed":
			box.ink = Color.WHITE.darkened(CommonsTheme.PRESS_DARKEN)
		button.add_theme_stylebox_override(state, box)
		boxes.append(box)
	var on_face: Callable = func() -> void:
		var tall: float = button.size.y if button.size.y > 0.0 else button.get_minimum_size().y
		for box: RoomBox in boxes:
			box.content_margin_left = roundf(ROOM.tag_face.x * tall + inset.x)
			box.content_margin_right = roundf(ROOM.tag_face.y * tall + inset.z)
	on_face.call()
	button.resized.connect(on_face)
	# The glow is the focus: the theme's ring would be a box round the tag.
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var tag: RoomBox = RoomBox.new(RoomParts.TAG, RoomShadow.Kind.NONE, inset)
	var tag_shape: Callable = func(to: RID, offset: Vector2, strength: Color) -> void:
		tag.draw_shape(to, Rect2(offset, button.size), strength)
	RoomGlow.behind(button, tag_shape)
	dark_words(button)
	BuyTicket.readable(button)
	RoomAnswer.swings_tag(button, button)
	return button


## Letters label on a scrap of village paper under a pin, for a heading on cork or on the
## wall over the counter.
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


## Draws a drawing pin's head on the canvas item to, its middle at a point, wide pixels
## across.
static func pin(to: RID, at: Vector2, wide: float = ROOM.pin_width) -> void:
	var head: Texture2D = art(RoomParts.PIN)
	var extent: Vector2 = Vector2(wide, 0.0)
	extent.y = extent.x * head.get_height() / head.get_width()
	head.draw_rect(to, Rect2(at - extent / 2.0, extent), false)


## Sets words, the labels and buttons of one row or document, at the chosen size of base.
static func set_words(words: Array[Control], base: int) -> void:
	for printed: Control in words:
		printed.add_theme_font_size_override("font_size", TextSize.px(base))
		# A label tells its holders its new size only on the next frame, and what is being
		# fitted measures them now.
		printed.update_minimum_size()


## Sets words down from where they are, a pixel at a time together, as far as it takes for
## fits to say yes, and none under Standard.
static func shrink_words(words: Array[Control], base: int, fits: Callable) -> void:
	while not bool(fits.call()) and step_down(words, base):
		pass


## Sets words down a pixel, none under Standard; false when all of them stand at it.
static func step_down(words: Array[Control], base: int) -> bool:
	var stepped: bool = false
	for printed: Control in words:
		var was: int = printed.get_theme_font_size("font_size")
		var smaller: int = maxi(was - 1, TextSize.least(base))
		stepped = stepped or smaller < was
		printed.add_theme_font_size_override("font_size", smaller)
		printed.update_minimum_size()
	return stepped


## A face with the bare top and foot of its line left out, in pixels, for a big word that
## stands close under another line or over an edge.
static func trimmed(face: FontVariation, bare: Vector2i) -> FontVariation:
	var made: FontVariation = face.duplicate()
	made.spacing_top = -bare.x
	made.spacing_bottom = -bare.y
	return made


## A button's words in dark ink in every state but off, for words on a paper part.
static func dark_words(button: Button) -> void:
	for state: String in ["", "_hover", "_pressed", "_hover_pressed", "_focus"]:
		button.add_theme_color_override("font%s_color" % state, ScreenKit.INK)
