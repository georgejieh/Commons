class_name DreadDressing
extends Control
## Set dressing for the dread layers, drawn over the room and under the cards, seats and
## controls: empty chairs, a household notice, redaction bars over the brigade notice, a
## spotlight and gilt trim on the player's seat, and the brigade roster. Each piece fades
## with its weight and none covers anything the player reads.

## Shader that draws the spotlight on the player's seat.
const LAMP_SHADER: Shader = preload("res://shaders/lamp_light.gdshader")
## Colour of the chairs.
const WOOD: Color = Color("2a1a10")
## Position and size of the brigade notice at the standard text size, clear of the seats,
## play lanes, hand, buttons and ledger. Its x starts on the board's left line (notice_at).
const NOTICE_BOX: Rect2 = Rect2(0, 608, 336, 126)
## Vertical padding of the brigade notice's paper, in pixels.
const NOTICE_PADDING: int = 18
## Horizontal padding of the brigade notice's paper, in pixels.
const NOTICE_SIDE: int = 28
## Position and size of the household notice: one line of text between the Cadre board
## and the trick's box, centred on the board's centre line (x is set at build time).
const POSTER_AT: Rect2 = Rect2(0, 314, 596, 80)
## Font size of the household notice at the standard text size.
const POSTER_SIZE: int = 24
## Positions of the empty chairs on the poster, in poster pixels.
const CHAIR_SPOTS: Array[Vector2] = [Vector2(31, 457), Vector2(1254, 483)]
## Position of the extra chair on the poster, in poster pixels.
const EXTRA_CHAIR_SPOT: Vector2 = Vector2(897, 556)
## The rectangles that make up a chair (back, seat, two legs), in poster pixels.
const CHAIR_PARTS: Array[Rect2] = [
	Rect2(0, 0, 12, 104), Rect2(0, 52, 70, 12), Rect2(58, 52, 12, 61), Rect2(0, 61, 12, 52)
]
## Number of redaction bars over the brigade notice, one per line.
const REDACTION_LINES: int = 3
## Redaction bar height as a fraction of the text line height.
const BAR_SHARE: float = 22.0 / 28.0
## How far the first redaction bar extends left of the text, in pixels.
const BAR_INSET: float = 4.0
## Per-line shift of a bar's left edge (x) and total width reduction (y), in pixels.
const BAR_STEP: Vector2 = Vector2(9, 30)

## Metadata key holding a chair's poster position.
const SPOT_META: StringName = &"poster_spot"

## Material of the spotlight on the player's seat; the dread layers set its parameters.
var spotlight_material: ShaderMaterial = ShaderMaterial.new()

## Panel holding the brigade notice text.
var notice_paper: PanelContainer = PanelContainer.new()
## Each piece of the dressing, by its id.
var pieces: Dictionary[String, Control] = {}
var _flash_until: Dictionary[String, int] = {}
var _notice_words: Label = Label.new()
var _bars: Control = Control.new()
var _roster: BrigadeRoster = BrigadeRoster.new()
## True once the roster has started to appear; it stays once started.
var _roster_begun: bool = false
## Whether the roster fits in the space it was last hung in.
var _roster_fits: bool = false
## True while the notice is hidden to make room for the Campaign tray.
var _notice_down: bool = false
var _notice_fade: Tween = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add_spotlight()
	_add_notice()
	_add_chairs("empty_chairs", CHAIR_SPOTS)
	_add_chairs("extra_chair", [EXTRA_CHAIR_SPOT] as Array[Vector2])
	_add_poster()
	_add_gilt()
	_roster.visible = false
	add_child(_roster)


## Positions the chairs on `poster` at its scale, and the gilt trim around `glass`.
func lay_on(poster: DeskPoster, glass: Rect2) -> void:
	for piece: String in ["empty_chairs", "extra_chair"]:
		for chair: Node in pieces[piece].get_children():
			var spot: Vector2 = chair.get_meta(SPOT_META)
			var chair_control: Control = chair as Control
			chair_control.position = poster.on_poster(spot) - global_position
			chair_control.scale = Vector2.ONE * poster.zoom()
	var trim: Control = pieces["gilt"]
	trim.position = glass.position
	trim.size = glass.size


## Rect of the brigade notice at the standard text size, its left edge on the board's left line.
static func notice_at() -> Rect2:
	return Rect2(Vector2(TableDesk.left_line(), NOTICE_BOX.position.y), NOTICE_BOX.size)


## Screen rect of the brigade notice, or an empty rect while it is hidden.
func notice_rect() -> Rect2:
	if not notice_paper.is_inside_tree() or _notice_down:
		return Rect2()
	return notice_paper.get_global_rect()


## Shows the notice with string key `key`; the redaction bars follow its text.
func post_notice(key: String) -> void:
	var text: String = tr(key)
	if _notice_words.text == text:
		return
	_notice_words.text = text
	# Update sizes now so the left column layout reads the correct top.
	_notice_words.update_minimum_size()
	notice_paper.update_minimum_size()
	_fit_notice()


## Key of the notice that wraps to the most lines on the paper, for tests.
func tallest_notice() -> String:
	var px: int = _notice_words.get_theme_font_size("font_size")
	var wrap_width: float = NOTICE_BOX.size.x - 2 * NOTICE_SIDE
	return BrigadeNotices.tallest(_notice_words.get_theme_font("font"), px, wrap_width)


## Text currently on the notice, for tests.
func notice_text() -> String:
	return _notice_words.text


## Top y position of the notice paper.
func notice_top() -> float:
	return notice_paper.position.y


## Hides (`down` true) or restores the notice and its bars. It fades, or switches
## instantly under reduced motion.
func take_down_notice(down: bool) -> void:
	if down == _notice_down:
		return
	_notice_down = down
	UiMotion.end(_notice_fade)
	var weight: float = 0.0 if down else 1.0
	if down:
		_bars.visible = false
	else:
		notice_paper.visible = true
	if UiMotion.reduced():
		notice_paper.modulate.a = weight
		notice_paper.visible = not down
		return
	_notice_fade = notice_paper.create_tween()
	_notice_fade.tween_property(
		notice_paper, "modulate:a", weight, UiMotion.PRESETS.hover_time * 2.0
	)
	if down:
		_notice_fade.tween_callback(notice_paper.hide)


## True while the notice is hidden, for tests.
func is_notice_down() -> bool:
	return _notice_down


## Places the roster under the right seat with its bottom at `foot_y`. It is hidden if it
## does not fit below `top_y`, or has not started to appear.
func hang_roster(top_y: float, foot_y: float) -> void:
	var extent: Vector2 = _roster.fit_into(foot_y - top_y)
	_roster.size = extent
	_roster.position = Vector2(TableDesk.seat_rect(Seats.RIGHT).position.x, foot_y - extent.y)
	_roster_fits = foot_y - extent.y >= top_y
	_roster.visible = _roster_fits and _roster_begun


## Starts showing the roster, if it fits. It fades in unless `quiet` is true (the table
## opened on a run already past this point) or motion is reduced.
func begin_roster(quiet: bool) -> void:
	if _roster_begun:
		return
	_roster_begun = true
	_roster.visible = _roster_fits
	if not quiet and _roster.visible:
		UiMotion.enter_at(_roster, 0.0, true)


## True once the roster has started to appear.
func roster_begun() -> bool:
	return _roster_begun


## The brigade roster shown under the right seat.
func roster() -> BrigadeRoster:
	return _roster


## Screen rect of the roster, or an empty rect while it is hidden.
func roster_rect() -> Rect2:
	return _roster.get_global_rect() if _roster.is_visible_in_tree() else Rect2()


## Sets the opacity of piece `piece` to `weight`; it is hidden at 0.
func show_piece(piece: String, weight: float) -> void:
	if not pieces.has(piece):
		return
	var flashing: bool = Time.get_ticks_msec() < _flash_until.get(piece, 0)
	var control: Control = pieces[piece]
	control.modulate.a = 1.0 if flashing else weight
	control.visible = (flashing or weight > 0.01) and not (piece == "redaction" and _notice_down)


## Shows a piece at full opacity for `seconds`, as a flicker. Pieces no layer drives hide
## again afterwards.
func flash_piece(piece: String, seconds: float) -> void:
	if not pieces.has(piece):
		return
	_flash_until[piece] = Time.get_ticks_msec() + int(seconds * 1000.0)
	show_piece(piece, 0.0)
	var control: Control = pieces[piece]
	var tween: Tween = control.create_tween()
	tween.tween_interval(seconds)
	tween.tween_callback(_end_flash.bind(piece))


func _end_flash(piece: String) -> void:
	_flash_until.erase(piece)
	var control: Control = pieces[piece]
	control.visible = control.visible and control.modulate.a < 1.0 and control.modulate.a > 0.01


## True while piece `piece` is visible, for tests.
func is_shown(piece: String) -> bool:
	return pieces.has(piece) and pieces[piece].visible


func _add_spotlight() -> void:
	var spotlight: ColorRect = ColorRect.new()
	spotlight_material.shader = LAMP_SHADER
	spotlight_material.set_shader_parameter("pool_center", Vector2(0.4, 0.84))
	spotlight_material.set_shader_parameter("pool_radius", Vector2(0.48, 0.3))
	spotlight_material.set_shader_parameter("darkness", 0.9)
	spotlight_material.set_shader_parameter("breathe", 0.0)
	spotlight.material = spotlight_material
	_place("spotlight", spotlight, Rect2(Vector2.ZERO, Vector2(1920, 1080)))
	spotlight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Builds the notice and its redaction bars. The notice is always present; only the bars
## come and go. At larger text sizes the paper grows upward.
func _add_notice() -> void:
	var notice: PanelContainer = notice_paper
	var paper: StyleBoxTexture = ScreenKit.paper_style(NOTICE_PADDING)
	paper.content_margin_left = NOTICE_SIDE
	paper.content_margin_right = NOTICE_SIDE
	notice.add_theme_stylebox_override("panel", paper)
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice.position = notice_at().position
	notice.custom_minimum_size = NOTICE_BOX.size
	var words: Label = _notice_words
	words.text = tr(BrigadeNotices.FIRST_NOTICE)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size = Vector2(NOTICE_BOX.size.x - 2 * NOTICE_SIDE, 0)
	# Centre the text block, sized to its widest line, so equal paper shows on both sides.
	words.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	words.add_theme_color_override("font_color", ScreenKit.INK)
	words.add_theme_font_size_override("font_size", TextSize.px(18))
	notice.add_child(words)
	add_child(notice)
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for line: int in REDACTION_LINES:
		var bar: ColorRect = ColorRect.new()
		bar.color = ScreenKit.INK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bars.add_child(bar)
	_place("redaction", _bars, notice_at())
	notice.resized.connect(_fit_notice)
	# Use the rect signal, not size: the bars follow the label's position too.
	words.item_rect_changed.connect(_fit_notice)
	_fit_notice()


## Sizes the notice to its text, growing upward from its bottom edge, and places one
## redaction bar over each of the first lines.
func _fit_notice() -> void:
	var words: Label = _notice_words
	var font: Font = words.get_theme_font("font")
	var px: int = words.get_theme_font_size("font_size")
	var wrap_width: float = NOTICE_BOX.size.x - 2 * NOTICE_SIDE
	var text_width: float = (
		font.get_multiline_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, wrap_width, px).x
	)
	if words.custom_minimum_size.x != ceilf(text_width):
		words.custom_minimum_size.x = ceilf(text_width)
	var paper_height: float = maxf(NOTICE_BOX.size.y, notice_paper.get_combined_minimum_size().y)
	var paper_position: Vector2 = Vector2(TableDesk.left_line(), notice_at().end.y - paper_height)
	if notice_paper.position != paper_position or notice_paper.size.y != paper_height:
		notice_paper.position = paper_position
		notice_paper.size = Vector2(NOTICE_BOX.size.x, paper_height)
	_bars.position = paper_position
	_bars.custom_minimum_size = notice_paper.size
	_bars.size = notice_paper.size
	var line_height: float = _notice_words.get_line_height()
	var pitch: float = line_height + _notice_words.get_theme_constant("line_spacing")
	var bar_height: float = roundf(line_height * BAR_SHARE)
	for line: int in _bars.get_child_count():
		var bar: ColorRect = _bars.get_child(line) as ColorRect
		var line_middle: float = _notice_words.position.y + line * pitch + line_height / 2.0
		var bar_left: float = _notice_words.position.x - BAR_INSET + line * BAR_STEP.x
		bar.position = Vector2(bar_left, roundf(line_middle - bar_height / 2.0))
		var bar_width: float = _notice_words.size.x + BAR_INSET - line * (BAR_STEP.x + BAR_STEP.y)
		bar.size = Vector2(bar_width, bar_height)


## Screen rects of the redaction bars, for tests.
func redaction_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for bar: Node in _bars.get_children():
		rects.append((bar as Control).get_global_rect())
	return rects


## The label holding the notice text, for tests.
func notice_words() -> Label:
	return _notice_words


func _add_chairs(piece: String, spots: Array[Vector2]) -> void:
	var group: Control = Control.new()
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for spot: Vector2 in spots:
		var chair: Control = Control.new()
		chair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chair.set_meta(SPOT_META, spot)
		var bounds: Rect2 = CHAIR_PARTS[0]
		for part: Rect2 in CHAIR_PARTS:
			bounds = bounds.merge(part)
			var board: ColorRect = ColorRect.new()
			board.color = WOOD
			board.position = part.position
			board.size = part.size
			board.mouse_filter = Control.MOUSE_FILTER_IGNORE
			chair.add_child(board)
		chair.size = bounds.size
		group.add_child(chair)
	_place(piece, group, Rect2(Vector2.ZERO, Vector2.ZERO))


func _add_poster() -> void:
	var poster_rect: Rect2 = POSTER_AT
	poster_rect.position.x = TableDesk.centre_x() - poster_rect.size.x / 2.0
	_place("poster", HouseholdNotice.new(POSTER_SIZE, poster_rect.size.x), poster_rect)


func _add_gilt() -> void:
	var trim: Panel = Panel.new()
	var style: StyleBoxFlat = _box(Color.TRANSPARENT, ScreenKit.HINT, 10)
	style.draw_center = false
	trim.add_theme_stylebox_override("panel", style)
	_place("gilt", trim, Rect2(Vector2.ZERO, Vector2.ZERO))


func _place(piece: String, control: Control, rect: Rect2) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(control)
	if rect.size != Vector2.ZERO:
		control.position = rect.position
		control.custom_minimum_size = rect.size
		control.size = rect.size
	control.visible = false
	pieces[piece] = control


static func _box(fill: Color, edge: Color, border_width: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(border_width)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 10
	box.content_margin_bottom = 10
	return box
