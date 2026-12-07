class_name DreadDressing
extends Control
## The dread layers' set dressing, drawn over the room and under the cards, seats and
## controls: empty chairs at the room's edge, a notice about your household under the Cadre
## board, black bars over the brigade notice, a spotlight on your seat and gilt trim for a
## landlord, and the brigade's roster under the right seat, whose names fade as the roster
## effect grows. The chairs, bars, spotlight and trim are flat rectangles and boxes drawn
## in code. Each piece fades with its weight; none covers anything the player reads, and
## the rules slip may stand in front of the right chair (ADR 0034, rule 6).

## The lamp shader the spotlight on the player's seat is drawn with.
const LAMP_SHADER: Shader = preload("res://shaders/lamp_light.gdshader")
## The dark wood the chairs and the bars of the dressing are drawn in.
const WOOD: Color = Color("2a1a10")
## The brigade notice's top and size at Standard, under the glass clear of the seats, play
## lanes, hand, buttons and ledger, its right edge clear of the trick's room; 12 px under
## the Campaigns' leaflets and over the strip that says what the player is. Across, it
## starts on the board's left line (notice_at).
const NOTICE_BOX: Rect2 = Rect2(0, 608, 336, 126)
## The brigade notice's paper padding over and under its words, in pixels.
const NOTICE_PADDING: int = 18
## The brigade notice's paper padding beside its words: 14 px inside its printed rule.
const NOTICE_SIDE: int = 28
## The household notice, a stamped slip under the glass, wide and low, between the Cadre
## board's foot (y 308) and the trick's box (y 400), 6 px clear of each, so it never
## covers either; its words on one line. It is centred on the board's centre line.
const POSTER_AT: Rect2 = Rect2(0, 314, 596, 80)
## The household notice's type at Standard.
const POSTER_SIZE: int = 24
## Where the empty chairs stand on the poster under the glass, in the poster's pixels.
const CHAIR_SPOTS: Array[Vector2] = [Vector2(31, 457), Vector2(1254, 483)]
## The extra chair's place on the poster, between the trick's foot and the hand.
const EXTRA_CHAIR_SPOT: Vector2 = Vector2(897, 556)
## A chair's boards, in the poster's pixels: its back, its seat, and its two legs.
const CHAIR_PARTS: Array[Rect2] = [
	Rect2(0, 0, 12, 104), Rect2(0, 52, 70, 12), Rect2(58, 52, 12, 61), Rect2(0, 61, 12, 52)
]
## How many redaction bars lie over the brigade notice, one a line.
const REDACTION_LINES: int = 3
## The brigade notice changes with every deal: this many notices for each stretch of a
## run.
const NOTICES: int = 4
## The last Year of the early stretch of a run, whose notices are plain and welcome.
const EARLY_UNTIL: int = 2
## The last Year of the middle stretch of a run, whose notices are a notch wrong.
const MID_UNTIL: int = 5
## A redaction bar's height as a share of a line of the notice's text.
const BAR_SHARE: float = 22.0 / 28.0
## How far a redaction bar starts left of the words, in pixels.
const BAR_INSET: float = 4.0
## How much further in, and how much shorter, each line down's bar starts, in pixels.
const BAR_STEP: Vector2 = Vector2(9, 30)

## Where a chair keeps its place on the poster.
const SPOT_META: StringName = &"poster_spot"

## The material of the spotlight on the player's seat, which the dread layers drive.
var spotlight_material: ShaderMaterial = ShaderMaterial.new()

## The brigade notice, typed, under the desk glass.
var notice_paper: PanelContainer = PanelContainer.new()
## Each piece of the dressing, by its id.
var pieces: Dictionary[String, Control] = {}
var _flash_until: Dictionary[String, int] = {}
var _notice_words: Label = Label.new()
var _bars: Control = Control.new()
var _roster: BrigadeRoster = BrigadeRoster.new()
## True once the roster's horror has begun on this table; it stays up from then.
var _roster_begun: bool = false
## Whether the roster fits where the right column last hung it.
var _roster_fits: bool = false
## True while the notice is taken down for the Campaign tray (ADR 0034, rule 8).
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


## Lays what the dressing draws on the poster where the poster lies under the glass, so
## it keeps its place on the paper (ADR 0046): the chairs where they stand on it, at its
## scale, and the landlord's gilt round the glass.
func lay_on(poster: DeskPoster, glass: Rect2) -> void:
	for piece: String in ["empty_chairs", "extra_chair"]:
		for chair: Node in pieces[piece].get_children():
			var spot: Vector2 = chair.get_meta(SPOT_META)
			var placed: Control = chair as Control
			placed.position = poster.on_poster(spot) - global_position
			placed.scale = Vector2.ONE * poster.zoom()
	var trim: Control = pieces["gilt"]
	trim.position = glass.position
	trim.size = glass.size


## Where the brigade notice stands at Standard, its left edge on the board's left line.
static func notice_at() -> Rect2:
	return Rect2(Vector2(TableDesk.left_line(), NOTICE_BOX.position.y), NOTICE_BOX.size)


## Where the brigade notice hangs on screen, for what must keep clear of it; nothing
## while it is taken down.
func notice_rect() -> Rect2:
	if not notice_paper.is_inside_tree() or _notice_down:
		return Rect2()
	return notice_paper.get_global_rect()


## The key of the notice the brigade has posted: plain and welcome in a run's early
## Years, a notch wrong in the middle ones and further wrong in the last. turn counts on
## with each Set and round, so the desk is not the same from one deal to the next.
static func notice_key(year: int, turn: int) -> String:
	var stretch: String = "late"
	if year <= EARLY_UNTIL:
		stretch = "early"
	elif year <= MID_UNTIL:
		stretch = "mid"
	return "dread.notice.%s.%d" % [stretch, posmod(turn, NOTICES)]


## Posts a notice by its key; its redaction bars follow its words.
func post_notice(key: String) -> void:
	var text: String = tr(key)
	if _notice_words.text == text:
		return
	_notice_words.text = text
	# Stood again at once, so whoever lays the left column out next reads its true top.
	_notice_words.update_minimum_size()
	notice_paper.update_minimum_size()
	_fit_notice()


## The words on the notice now, for tests.
func notice_text() -> String:
	return _notice_words.text


## Where the notice's top stands when it is up, at the text size now.
func notice_top() -> float:
	return notice_paper.position.y


## Takes the notice and its bars away while the left column needs its room, and back after:
## it fades as the other pieces do, at once under reduced motion.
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


## True while the notice is taken down for the Campaign tray, for tests.
func is_notice_down() -> bool:
	return _notice_down


## Hangs the roster under the right seat, its foot at foot, when it fits below top (its
## names fit down to Standard), else takes it down; up only once its horror has begun.
func hang_roster(top: float, foot: float) -> void:
	var extent: Vector2 = _roster.fit_into(foot - top)
	_roster.size = extent
	_roster.position = Vector2(TableDesk.seat_rect(Seats.RIGHT).position.x, foot - extent.y)
	_roster_fits = foot - extent.y >= top
	_roster.visible = _roster_fits and _roster_begun


## The roster's horror has begun: the first name is leaving, plainly. It goes up where the
## column has room and stays for the run, fading in by the motion kit unless quiet (a table
## opened on a run already past this) or under reduced motion, when it is simply there.
func begin_roster(quiet: bool) -> void:
	if _roster_begun:
		return
	_roster_begun = true
	_roster.visible = _roster_fits
	if not quiet and _roster.visible:
		UiMotion.enter_at(_roster, 0.0, true)


## True once the roster's horror has begun on this table.
func roster_begun() -> bool:
	return _roster_begun


## The brigade's roster under the right seat, whose names fade as the roster effect grows.
func roster() -> BrigadeRoster:
	return _roster


## Where the roster hangs on screen, or nothing while it is down.
func roster_rect() -> Rect2:
	return _roster.get_global_rect() if _roster.is_visible_in_tree() else Rect2()


## Fades a piece to weight; at 0 it is hidden.
func show_piece(piece: String, weight: float) -> void:
	if not pieces.has(piece):
		return
	var flashing: bool = Time.get_ticks_msec() < _flash_until.get(piece, 0)
	var control: Control = pieces[piece]
	control.modulate.a = 1.0 if flashing else weight
	control.visible = (flashing or weight > 0.01) and not (piece == "redaction" and _notice_down)


## Shows a piece in full for a moment, as a flicker. Pieces no layer drives, such as the
## extra chair, hide again on their own.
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


## True while a piece of the dressing is visible, for tests.
func is_shown(piece: String) -> bool:
	return pieces.has(piece) and pieces[piece].visible


func _add_spotlight() -> void:
	var spot: ColorRect = ColorRect.new()
	spotlight_material.shader = LAMP_SHADER
	spotlight_material.set_shader_parameter("pool_center", Vector2(0.4, 0.84))
	spotlight_material.set_shader_parameter("pool_radius", Vector2(0.48, 0.3))
	spotlight_material.set_shader_parameter("darkness", 0.9)
	spotlight_material.set_shader_parameter("breathe", 0.0)
	spot.material = spotlight_material
	_place("spotlight", spot, Rect2(Vector2.ZERO, Vector2(1920, 1080)))
	spot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## The brigade notice is always under the glass; only its redaction bars come and go. At a
## larger text size its paper grows upward (ADR 0034), its bottom and left edges kept, so
## it never reaches the status line under it, and the bars follow the lines of its text.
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
	words.text = tr(DreadDressing.notice_key(1, 0))
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size = Vector2(NOTICE_BOX.size.x - 2 * NOTICE_SIDE, 0)
	# The words' block stands in the paper's middle, as wide as its widest line, so the
	# paper shows as much of itself at each side of them.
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
	# Its rect, not its size: the bars follow where the notice sets its words.
	words.item_rect_changed.connect(_fit_notice)
	_fit_notice()


## Stands the notice as tall as its words need, up from its bottom edge, and lays a bar
## over each of the first lines of its text, centred on the line.
func _fit_notice() -> void:
	var words: Label = _notice_words
	var font: Font = words.get_theme_font("font")
	var px: int = words.get_theme_font_size("font_size")
	var measure: float = NOTICE_BOX.size.x - 2 * NOTICE_SIDE
	var block: float = (
		font.get_multiline_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, measure, px).x
	)
	if words.custom_minimum_size.x != ceilf(block):
		words.custom_minimum_size.x = ceilf(block)
	var tall: float = maxf(NOTICE_BOX.size.y, notice_paper.get_combined_minimum_size().y)
	var top: Vector2 = Vector2(TableDesk.left_line(), notice_at().end.y - tall)
	if notice_paper.position != top or notice_paper.size.y != tall:
		notice_paper.position = top
		notice_paper.size = Vector2(NOTICE_BOX.size.x, tall)
	_bars.position = top
	_bars.custom_minimum_size = notice_paper.size
	_bars.size = notice_paper.size
	var line_tall: float = _notice_words.get_line_height()
	var pitch: float = line_tall + _notice_words.get_theme_constant("line_spacing")
	var bar_tall: float = roundf(line_tall * BAR_SHARE)
	for line: int in _bars.get_child_count():
		var bar: ColorRect = _bars.get_child(line) as ColorRect
		var middle: float = _notice_words.position.y + line * pitch + line_tall / 2.0
		var left: float = _notice_words.position.x - BAR_INSET + line * BAR_STEP.x
		bar.position = Vector2(left, roundf(middle - bar_tall / 2.0))
		var wide: float = _notice_words.size.x + BAR_INSET - line * (BAR_STEP.x + BAR_STEP.y)
		bar.size = Vector2(wide, bar_tall)


## The rects the redaction bars cover, on screen, for tests.
func redaction_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for bar: Node in _bars.get_children():
		rects.append((bar as Control).get_global_rect())
	return rects


## The notice's words, for tests.
func notice_words() -> Label:
	return _notice_words


func _add_chairs(piece: String, spots: Array[Vector2]) -> void:
	var group: Control = Control.new()
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for spot: Vector2 in spots:
		var chair: Control = Control.new()
		chair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chair.set_meta(SPOT_META, spot)
		var whole: Rect2 = CHAIR_PARTS[0]
		for part: Rect2 in CHAIR_PARTS:
			whole = whole.merge(part)
			var board: ColorRect = ColorRect.new()
			board.color = WOOD
			board.position = part.position
			board.size = part.size
			board.mouse_filter = Control.MOUSE_FILTER_IGNORE
			chair.add_child(board)
		chair.size = whole.size
		group.add_child(chair)
	_place(piece, group, Rect2(Vector2.ZERO, Vector2.ZERO))


func _add_poster() -> void:
	var at: Rect2 = POSTER_AT
	at.position.x = TableDesk.centre_x() - at.size.x / 2.0
	_place("poster", HouseholdNotice.new(POSTER_SIZE, at.size.x), at)


func _add_gilt() -> void:
	var trim: Panel = Panel.new()
	var style: StyleBoxFlat = _box(Color.TRANSPARENT, ScreenKit.HINT, 10)
	style.draw_center = false
	trim.add_theme_stylebox_override("panel", style)
	_place("gilt", trim, Rect2(Vector2.ZERO, Vector2.ZERO))


func _place(piece: String, control: Control, at: Rect2) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(control)
	if at.size != Vector2.ZERO:
		control.position = at.position
		control.custom_minimum_size = at.size
		control.size = at.size
	control.visible = false
	pieces[piece] = control


static func _box(fill: Color, edge: Color, width: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(width)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 10
	box.content_margin_bottom = 10
	return box
