class_name TutorialSlip
extends Container
## Wang's slip in the arrival (ADR 0026, ADR 0046): what he says now, so it is the torn
## scrap a villager's words are on at the table (the same painted part, nine-patched, with
## the shadow of a slip lying on the glass), his face in the keyline and under the clip it
## wears on his seat card, and his line in dark ink beside it. The face and the words
## stand the same distance from the paper's torn edge at every side. It stands beside what
## it points at, never over it nor over the player's hand, and pulses once when an action
## is refused. A follow-up line holds with "Got it" under the face until the player takes
## it: the desk's brass plate in its ready look, one size for every label at a text size,
## always in the same place in the slip, which grows downward to take it and never moves
## its top. Under reduced motion its own paper darkens toward the refusal's red for a
## moment instead of the pulse, in its torn shape, with a cross of two strokes in its top
## right corner, so the refusal does not rest on colour alone (ADR 0035).

## The slip's usual width in pixels.
const WIDTH: float = 540.0
## The size of Wang's face, in pixels.
const FACE: Vector2 = Vector2(96, 112)
## The type size of the slip's line, at Standard.
const TEXT_SIZE: int = 24
## The gap the slip keeps from the thing it stands beside.
const GAP: float = 28.0
## The gap the slip keeps from the screen's edge.
const MARGIN: float = 16.0
## The plate's words at Standard: a quiet control's, as the table's Menu.
const GO_ON_SIZE: int = 18
## Every label the plate takes, so it is as wide as the widest of them.
const LABELS: Array[String] = ["tip.got_it"]
## How often the slip is laid again with its torn edge read where its things now stand.
const TORN_PASSES: int = 2

## "Got it" under Wang's face, which holds a follow-up line until the player takes it.
var go_on: PropButton = PropButton.new("", "", PropButton.Opens.ON_HOVER, false)

var _desk: DeskTop = TableDesk.DESK
var _paper: RoomBox = RoomBox.new(RoomParts.SCRAP, RoomShadow.Kind.STANDS)
var _face: ClipPortrait = ClipPortrait.new(FACE)
var _text: Label = Label.new()
var _alarm: bool = false
## The width the slip was last given.
var _wide: float = WIDTH
## The tallest the slip may stand where it was last stood.
var _most: float = INF


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_color_override("font_color", ScreenKit.INK)
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	go_on.text = tr("tip.got_it")
	go_on.visible = false
	# Ready while it shows: the glow the desk's plates wear when they can be pressed.
	go_on.glow().lit_by = go_on.is_visible_in_tree
	for child: Control in [_face, _text, go_on]:
		add_child(child)
	_apply_sizes()
	visible = false


## Sets the picture of Wang's face.
func set_face(face: Texture2D) -> void:
	_face.picture.texture = face


## Makes the slip width wide, or WIDTH, its line wrapping to fit; its height follows.
func set_width(wide: float) -> void:
	if is_equal_approx(wide, _wide):
		return
	_wide = wide
	_fit()
	_relay()


## Lets the slip stand no taller than most, with "Got it" under its face: a line that would
## stand taller is set smaller, never under Standard (ADR 0034). INF for no bound.
func set_most_tall(most: float) -> void:
	if is_equal_approx(most, _most) or (is_inf(most) and is_inf(_most)):
		return
	_most = most
	_fit()
	_relay()


## Shows the line, sized to it, at the text size chosen now: the slip outlives screens. A
## slip that was away comes in.
func say(spoken: String) -> void:
	var coming: bool = not visible and not spoken.is_empty()
	_text.text = WordBox.last_two_held(spoken)
	_apply_sizes()
	_fit()
	visible = not spoken.is_empty()
	_relay()
	if coming:
		UiMotion.enter_at(self, 0.0, true)


## Shows "Got it" under the face, or takes it away: the slip grows down to take it.
func show_go_on(on: bool) -> void:
	if go_on.visible == on:
		return
	go_on.visible = on
	_relay()
	if on:
		UiMotion.enter_at(go_on, 0.0, true)


## The line the slip says now, as the table gives it; for tests.
func line() -> String:
	return _text.text.replace(WordBox.NO_BREAK, " ")


## The font size the line is drawn at now; for tests.
func text_size() -> int:
	return _text.get_theme_font_size("font_size")


## Where the plate stands in the slip's own pixels, shown or not; for tests.
func plate_rect() -> Rect2:
	return _rects()["plate"]


## Where the face's keyline stands in the slip's own pixels; for tests.
func face_rect() -> Rect2:
	return _rects()["face"]


## Where the words stand in the slip's own pixels; for tests.
func words_rect() -> Rect2:
	return _rects()["words"]


## The room between the scrap's torn edge and what stands on it, the same at every side.
static func paper_inset() -> Vector4:
	var edge: Vector3 = TableDesk.DESK.scrap_edge
	var pad: float = TableDesk.DESK.tutor_pad
	return Vector4(edge.x + pad, edge.z + pad, edge.y + pad, edge.z + pad)


## The scrap a villager's words are on, as a panel for the arrival's other papers (TipSlip,
## SkipConfirm), what it holds standing the slip's inset inside its torn edge.
static func scrap() -> PanelContainer:
	var shade: RoomShadow.Kind = RoomShadow.Kind.STANDS
	return RoomKit.panel(RoomParts.SCRAP, shade, TutorialSlip.paper_inset())


## One of the desk's brass plates with words, for the arrival's papers: one size for every
## label in keys at the text size chosen now (fit_plate).
static func brass_plate(words: String, keys: Array[String]) -> PropButton:
	var made: PropButton = PropButton.new("", "", PropButton.Opens.ON_HOVER, false)
	made.text = words
	TutorialSlip.fit_plate(made, keys)
	return made


## Sets a plate's words at the text size chosen now and its size to the widest of keys.
static func fit_plate(made: PropButton, keys: Array[String]) -> void:
	RoomKit.set_words([made] as Array[Control], GO_ON_SIZE)
	made.plate_least = TutorialSlip.plate_size(made.get_theme_font("font"), keys)


## A plate's size at the text size chosen now: the desk's label round the widest of keys'
## words, at the label's own inset, as Play's and Pass's plates are round their words.
static func plate_size(font: Font, keys: Array[String] = LABELS) -> Vector2:
	var inset_words: Vector4 = RoomKit.ROOM.label_inset
	var px: int = TextSize.px(GO_ON_SIZE)
	var widest: float = 0.0
	for key: String in keys:
		var words: String = TranslationServer.translate(key)
		widest = maxf(widest, font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	var tall: float = font.get_height(px) + inset_words.y + inset_words.w
	return Vector2(ceilf(widest + inset_words.x + inset_words.z), ceilf(tall))


## Stands beside target, keeping clear of it and of every rect in avoid, on screen. The
## first place that fits wins (spot).
func place(target: Rect2, avoid: Array[Rect2], screen: Vector2) -> void:
	reset_size()
	global_position = TutorialSlip.spot(size, target, avoid, screen)


## Stands with its top left corner at corner, where it is as clear there of target and of
## avoid as place() keeps it, and says whether it could: a follow-up keeps its step's
## corner on the same page.
func stand_at(corner: Vector2, target: Rect2, avoid: Array[Rect2], screen: Vector2) -> bool:
	reset_size()
	var rect: Rect2 = Rect2(_kept_on(corner, size, screen), size)
	if not TutorialSlip.clear(rect, target, avoid):
		return false
	global_position = rect.position
	return true


## Stays where it stands, moved only as far as the screen's edge asks: a line that has
## outlived the thing it stood by, and grown, still ends on the screen.
func keep_on(screen: Vector2) -> void:
	reset_size()
	global_position = TutorialSlip._kept_on(global_position, size, screen)


## Where a slip of this size stands beside target, clear of it by GAP and of avoid: right
## and left, centred on the target, then lined up with its top or its foot; above and
## below, centred on it and then lined up with either of its edges; then above and below
## slid just past each rect it must keep clear of, nearest the target first; then, where
## none of those is clear, any of those lines across with any of those columns, or with a
## rect's top or foot, as a shelf's, nearest the target first. A place the screen's edge
## pushes back into the gap is not taken.
static func spot(extent: Vector2, target: Rect2, avoid: Array[Rect2], screen: Vector2) -> Vector2:
	var middle: Vector2 = target.get_center()
	var tries: Array[Vector2] = []
	for x: float in [target.end.x + GAP, target.position.x - GAP - extent.x]:
		for y: float in [middle.y - extent.y / 2.0, target.position.y, target.end.y - extent.y]:
			tries.append(Vector2(x, y))
	var above: float = target.position.y - GAP - extent.y
	var below: float = target.end.y + GAP
	for y: float in [above, below]:
		for x: float in [middle.x - extent.x / 2.0, target.position.x, target.end.x - extent.x]:
			tries.append(Vector2(x, y))
	var slid: Array[Vector2] = []
	for y: float in [above, below]:
		for other: Rect2 in avoid:
			slid.append(Vector2(other.end.x + GAP, y))
			slid.append(Vector2(other.position.x - GAP - extent.x, y))
	# Nearest the target first, so the slip stays by what it points at.
	var near: Callable = func(a: Vector2, b: Vector2) -> bool:
		return (a + extent / 2.0).distance_to(middle) < (b + extent / 2.0).distance_to(middle)
	slid.sort_custom(near)
	tries.append_array(slid)
	var xs: Array[float] = [middle.x - extent.x / 2.0, target.position.x, target.end.x - extent.x]
	var ys: Array[float] = [above, below]
	for other: Rect2 in avoid:
		xs.append_array([other.end.x + GAP, other.position.x - GAP - extent.x])
		ys.append_array([other.position.y - GAP - extent.y, other.end.y + GAP])
	var across: Array[Vector2] = []
	for y: float in ys:
		for x: float in xs:
			across.append(Vector2(x, y))
	across.sort_custom(near)
	tries.append_array(across)
	for at: Vector2 in tries:
		var rect: Rect2 = Rect2(_kept_on(at, extent, screen), extent)
		if TutorialSlip.clear(rect, target, avoid):
			return rect.position
	return _kept_on(tries[6], extent, screen)


## Whether a slip at rect keeps clear of every rect in avoid and GAP clear of target.
static func clear(rect: Rect2, target: Rect2, avoid: Array[Rect2]) -> bool:
	# Less a pixel, so a slip standing exactly its gap off is clear.
	if target.has_area() and target.grow(GAP - 1.0).intersects(rect):
		return false
	return not avoid.any(func(other: Rect2) -> bool: return other.intersects(rect))


static func _kept_on(at: Vector2, extent: Vector2, screen: Vector2) -> Vector2:
	var high: Vector2 = (screen - extent - Vector2.ONE * MARGIN).max(Vector2.ONE * MARGIN)
	return at.clamp(Vector2.ONE * MARGIN, high)


## Once per refused action: a pulse, or under reduced motion its mark (RefusalMark).
func refuse() -> void:
	if not UiMotion.reduced():
		UiMotion.pulse(self)
		return
	_alarm = true
	queue_redraw()
	var tween: Tween = create_tween()
	tween.tween_interval(RefusalMark.SECONDS)
	tween.tween_callback(_calm)


func _calm() -> void:
	_alarm = false
	queue_redraw()


## Where the cross is drawn while the slip refuses, in the slip's own pixels.
func cross_rect() -> Rect2:
	return RefusalMark.cross_rect(size)


## True while the cross shows: only under reduced motion, for as long as the tint.
func shows_cross() -> bool:
	return _alarm


## What the paper is darkened with now, drawn over it in its own shape; for tests.
func paper_tint() -> Color:
	return RefusalMark.tint(_alarm)


func _apply_sizes() -> void:
	_text.add_theme_font_size_override("font_size", TextSize.px(TEXT_SIZE))
	TutorialSlip.fit_plate(go_on, LABELS)


## The line at the text size chosen now, or smaller where the slip would stand taller than
## it may.
func _fit() -> void:
	var fits: Callable = func(px: int) -> bool:
		return tall_for(_text.text, _wide, true, px) <= _most
	_text.add_theme_font_size_override("font_size", TextSize.fit(TEXT_SIZE, TEXT_SIZE, fits))


func _relay() -> void:
	update_minimum_size()
	reset_size()
	queue_sort()


func _get_minimum_size() -> Vector2:
	return Vector2(_wide, tall_for(_text.text, _wide, go_on.visible, text_size()))


## How tall the slip stands saying spoken at width wide, with the plate or without, its
## words at px, or at the text size chosen now at 0.
func tall_for(spoken: String, wide: float, with_plate: bool, px: int = 0) -> float:
	return _rects_for(WordBox.last_two_held(spoken), wide, px, with_plate)["paper"].size.y


func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN:
		return
	var rects: Dictionary[String, Rect2] = _rects()
	fit_child_in_rect(_face, rects["face"])
	fit_child_in_rect(_text, rects["words"])
	fit_child_in_rect(go_on, rects["plate"])


## The face, the plate under it and the words beside them, in the slip's own pixels: the
## face at the paper's inset, the plate centred under it, the words to the inset at the
## right, centred on the face while they are no taller than it; and the paper round them.
func _rects() -> Dictionary[String, Rect2]:
	return _rects_for(_text.text, _wide, text_size(), go_on.visible)


## Laid at the scrap's usual inset, then again with its torn edge read beside its things.
func _rects_for(spoken: String, wide: float, px: int, plate: bool) -> Dictionary[String, Rect2]:
	var rects: Dictionary[String, Rect2] = _laid(spoken, wide, px, plate, paper_inset())
	for _again: int in TORN_PASSES:
		rects = _laid(spoken, wide, px, plate, _torn(rects))
	return rects


## tutor_pad inside the torn paint beside the face and the lowest thing; the right is ragged.
func _torn(rects: Dictionary[String, Rect2]) -> Vector4:
	var face: Rect2 = rects["face"]
	var lowest: Rect2 = rects["lowest"]
	var pad: float = _desk.tutor_pad
	return Vector4(
		_paper.paint_in(rects["paper"], SIDE_LEFT, face.position.y, face.end.y) + pad,
		_paper.paint_in(rects["paper"], SIDE_TOP, face.position.x, face.end.x) + pad,
		paper_inset().z,
		_paper.paint_in(rects["paper"], SIDE_BOTTOM, lowest.position.x, lowest.end.x) + pad
	)


func _laid(
	spoken: String, wide: float, px: int, plate: bool, room: Vector4
) -> Dictionary[String, Rect2]:
	var face: Rect2 = Rect2(Vector2(room.x, room.y), _face.get_combined_minimum_size())
	var plate_extent: Vector2 = go_on.get_combined_minimum_size()
	var column: float = maxf(face.size.x, plate_extent.x)
	var plate_x: float = room.x + (column - plate_extent.x) / 2.0
	var plate_y: float = face.end.y + _desk.tutor_plate_gap
	var left: float = room.x + column + _desk.tutor_face_gap
	var across: float = maxf(wide - left - room.z, 1.0)
	var tall: float = _words_tall(spoken, across, px if px > 0 else TextSize.px(TEXT_SIZE))
	var top: float = room.y + maxf((face.size.y - tall) / 2.0, 0.0)
	var rects: Dictionary[String, Rect2] = {}
	rects["face"] = face
	rects["plate"] = Rect2(Vector2(plate_x, plate_y), plate_extent)
	rects["words"] = Rect2(left, top, across, tall)
	var lowest: Rect2 = face if face.end.y >= rects["words"].end.y else rects["words"]
	if plate and rects["plate"].end.y > lowest.end.y:
		lowest = rects["plate"]
	rects["lowest"] = lowest
	rects["paper"] = Rect2(0.0, 0.0, wide, lowest.end.y + room.w)
	return rects


## How tall spoken stands wrapped across across at px, as the label sets it.
func _words_tall(spoken: String, across: float, px: int) -> float:
	var font: Font = _text.get_theme_font("font")
	var flags: int = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
	flags |= TextServer.BREAK_ADAPTIVE
	var block: Vector2 = font.get_multiline_string_size(
		spoken, HORIZONTAL_ALIGNMENT_LEFT, across, px, -1, flags
	)
	var lines: int = maxi(roundi(block.y / font.get_height(px)), 1)
	var gaps: float = _text.get_theme_constant("line_spacing") * (lines - 1)
	return font.get_height(px) * lines + gaps


func _draw() -> void:
	_paper.draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
	if not _alarm:
		return
	RefusalMark.draw(self, _paper)
