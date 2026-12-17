class_name TutorialSlip
extends Container
## Wang's slip in the tutorial: a torn scrap with his face and his line, placed beside its
## target without covering it or the hand. A follow-up line adds a "Got it" plate and grows
## downward. A refused action pulses it; with reduced motion it darkens and shows a cross.

## The slip's usual width in pixels.
const WIDTH: float = 540.0
## The size of Wang's face, in pixels.
const FACE: Vector2 = Vector2(96, 112)
## Font size of the slip's line at the standard text size.
const TEXT_SIZE: int = 24
## The gap the slip keeps from the element it sits beside.
const GAP: float = 28.0
## The gap the slip keeps from the screen's edge.
const MARGIN: float = 16.0
## Font size of the plate's label at the standard text size.
const GO_ON_SIZE: int = 18
## Every label the plate may show, so it is sized to the widest of them.
const LABELS: Array[String] = ["tip.got_it"]
## How many times the slip is laid out again, so its layout accounts for the torn edge.
const TORN_PASSES: int = 2

## The "Got it" plate under Wang's face, which holds a follow-up line until pressed.
var go_on: PropButton = PropButton.new("", "", PropButton.Opens.ON_HOVER, false)

var _desk: DeskTop = TableDesk.DESK
var _paper: RoomBox = RoomBox.new(RoomParts.SCRAP, RoomShadow.Kind.STANDS)
var _face: ClipPortrait = ClipPortrait.new(FACE)
var _text: Label = Label.new()
var _alarm: bool = false
## The width the slip was last given.
var _wide: float = WIDTH
## The tallest the slip may be where it was last placed.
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


## Sets the slip's width; its line wraps to fit and its height follows.
func set_width(width: float) -> void:
	if is_equal_approx(width, _wide):
		return
	_wide = width
	_fit()
	_relay()


## Limits the slip's height to `max_height`, counting the "Got it" plate: a line that would
## be taller is set smaller, down to the minimum text size. INF means no limit.
func set_most_tall(max_height: float) -> void:
	if is_equal_approx(max_height, _most) or (is_inf(max_height) and is_inf(_most)):
		return
	_most = max_height
	_fit()
	_relay()


## Shows `spoken` at the current text size, and animates the slip in if it was hidden.
func say(spoken: String) -> void:
	var coming: bool = not visible and not spoken.is_empty()
	_text.text = WordBox.tutor_held(spoken)
	_apply_sizes()
	_fit()
	visible = not spoken.is_empty()
	_relay()
	if coming:
		UiMotion.enter_at(self, 0.0, true)


## Shows or hides the "Got it" plate under the face; the slip grows downward to fit it.
func show_go_on(is_shown: bool) -> void:
	if go_on.visible == is_shown:
		return
	go_on.visible = is_shown
	_relay()
	if is_shown:
		UiMotion.enter_at(go_on, 0.0, true)


## The line shown, with no-break spaces turned back into spaces, for tests.
func line() -> String:
	return _text.text.replace(WordBox.NO_BREAK, " ")


## The font size the line is drawn at, for tests.
func text_size() -> int:
	return _text.get_theme_font_size("font_size")


## The plate's rectangle in the slip's own pixels, shown or not, for tests.
func plate_rect() -> Rect2:
	return _rects()["plate"]


## The face's rectangle in the slip's own pixels, for tests.
func face_rect() -> Rect2:
	return _rects()["face"]


## The words' rectangle in the slip's own pixels, for tests.
func words_rect() -> Rect2:
	return _rects()["words"]


## Insets (left, top, right, bottom) between the scrap's torn edge and its contents.
static func paper_inset() -> Vector4:
	var edge: Vector3 = TableDesk.DESK.scrap_edge
	var pad: float = TableDesk.DESK.tutor_pad
	return Vector4(edge.x + pad, edge.z + pad, edge.y + pad, edge.z + pad)


## The scrap panel used for villager speech, for the other tutorial papers (TipSlip,
## SkipConfirm); contents are inset by paper_inset().
static func scrap() -> PanelContainer:
	var shade: RoomShadow.Kind = RoomShadow.Kind.STANDS
	return RoomKit.panel(RoomParts.SCRAP, shade, TutorialSlip.paper_inset())


## A brass plate button showing `words`, sized to the widest label in `keys` (see fit_plate).
static func brass_plate(
	words: String, keys: Array[String], words_size: int = GO_ON_SIZE
) -> PropButton:
	var plate: PropButton = PropButton.new("", "", PropButton.Opens.ON_HOVER, false)
	plate.text = words
	TutorialSlip.fit_plate(plate, keys, words_size)
	return plate


## Sets the plate's font size to `words_size` at the current text size and its width to the
## widest of `keys`.
static func fit_plate(plate: PropButton, keys: Array[String], words_size: int = GO_ON_SIZE) -> void:
	RoomKit.set_words([plate] as Array[Control], words_size)
	plate.plate_least = TutorialSlip.plate_size(plate.get_theme_font("font"), keys, words_size)


## Plate size at the current text size: the widest label in `keys` at `words_size` plus the
## desk label's insets, as for the Play and Pass plates.
static func plate_size(
	font: Font, keys: Array[String] = LABELS, words_size: int = GO_ON_SIZE
) -> Vector2:
	var inset_words: Vector4 = RoomKit.ROOM.label_inset
	var px: int = TextSize.px(words_size)
	var widest: float = 0.0
	for key: String in keys:
		var words: String = TranslationServer.translate(key)
		widest = maxf(widest, font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	var height: float = font.get_height(px) + inset_words.y + inset_words.w
	return Vector2(ceilf(widest + inset_words.x + inset_words.z), ceilf(height))


## Places the slip beside `target`, clear of it and of every rect in `avoid`, within `screen`.
## The first position that fits wins (see spot).
func place(target: Rect2, avoid: Array[Rect2], screen: Vector2) -> void:
	reset_size()
	global_position = TutorialSlip.spot(size, target, avoid, screen)


## Places the slip's top left at `corner` if it is as clear of `target` and `avoid` as place()
## would keep it, and returns whether it did, so a follow-up keeps its step's position.
func stand_at(corner: Vector2, target: Rect2, avoid: Array[Rect2], screen: Vector2) -> bool:
	reset_size()
	var rect: Rect2 = Rect2(_kept_on(corner, size, screen), size)
	if not TutorialSlip.clear(rect, target, avoid):
		return false
	global_position = rect.position
	return true


## Keeps the slip where it is, moved only as far as needed to stay on `screen`.
func keep_on(screen: Vector2) -> void:
	reset_size()
	global_position = TutorialSlip._kept_on(global_position, size, screen)


## Top left position for a slip of size `extent` beside `target`, clear of it by GAP and of
## `avoid`. Candidates are tried in order: right and left of the target (centred, then aligned
## to its top or bottom); above and below (centred, then aligned to either side); above and
## below shifted past each rect to avoid, nearest the target first; then any combination of
## those rows and columns, nearest first. A position the screen edge pushes into the gap is
## rejected.
static func spot(extent: Vector2, target: Rect2, avoid: Array[Rect2], screen: Vector2) -> Vector2:
	var middle: Vector2 = target.get_center()
	var candidates: Array[Vector2] = []
	for x: float in [target.end.x + GAP, target.position.x - GAP - extent.x]:
		for y: float in [middle.y - extent.y / 2.0, target.position.y, target.end.y - extent.y]:
			candidates.append(Vector2(x, y))
	var above: float = target.position.y - GAP - extent.y
	var below: float = target.end.y + GAP
	for y: float in [above, below]:
		for x: float in [middle.x - extent.x / 2.0, target.position.x, target.end.x - extent.x]:
			candidates.append(Vector2(x, y))
	var slid_candidates: Array[Vector2] = []
	for y: float in [above, below]:
		for other: Rect2 in avoid:
			slid_candidates.append(Vector2(other.end.x + GAP, y))
			slid_candidates.append(Vector2(other.position.x - GAP - extent.x, y))
	# Nearest the target first, so the slip stays close to what it points at.
	var by_distance: Callable = func(a: Vector2, b: Vector2) -> bool:
		return (a + extent / 2.0).distance_to(middle) < (b + extent / 2.0).distance_to(middle)
	slid_candidates.sort_custom(by_distance)
	candidates.append_array(slid_candidates)
	var xs: Array[float] = [middle.x - extent.x / 2.0, target.position.x, target.end.x - extent.x]
	var ys: Array[float] = [above, below]
	for other: Rect2 in avoid:
		xs.append_array([other.end.x + GAP, other.position.x - GAP - extent.x])
		ys.append_array([other.position.y - GAP - extent.y, other.end.y + GAP])
	var across: Array[Vector2] = []
	for y: float in ys:
		for x: float in xs:
			across.append(Vector2(x, y))
	across.sort_custom(by_distance)
	candidates.append_array(across)
	for candidate: Vector2 in candidates:
		var rect: Rect2 = Rect2(_kept_on(candidate, extent, screen), extent)
		if TutorialSlip.clear(rect, target, avoid):
			return rect.position
	return _kept_on(candidates[6], extent, screen)


## True when a slip at `rect` is clear of every rect in `avoid` and GAP away from `target`.
static func clear(rect: Rect2, target: Rect2, avoid: Array[Rect2]) -> bool:
	# One pixel less, so a slip exactly GAP away counts as clear.
	if target.has_area() and target.grow(GAP - 1.0).intersects(rect):
		return false
	return not avoid.any(func(other: Rect2) -> bool: return other.intersects(rect))


static func _kept_on(top_left: Vector2, extent: Vector2, screen: Vector2) -> Vector2:
	var max_corner: Vector2 = (screen - extent - Vector2.ONE * MARGIN).max(Vector2.ONE * MARGIN)
	return top_left.clamp(Vector2.ONE * MARGIN, max_corner)


## Signals a refused action: a pulse, or with reduced motion the RefusalMark tint and cross.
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


## The cross's rectangle in the slip's own pixels.
func cross_rect() -> Rect2:
	return RefusalMark.cross_rect(size)


## True while the cross shows (reduced motion only, as long as the tint).
func shows_cross() -> bool:
	return _alarm


## The tint colour currently drawn over the paper, for tests.
func paper_tint() -> Color:
	return RefusalMark.tint(_alarm)


func _apply_sizes() -> void:
	_text.add_theme_font_size_override("font_size", TextSize.px(TEXT_SIZE))
	TutorialSlip.fit_plate(go_on, LABELS)


# Uses the current text size, or smaller when the slip would exceed its maximum height.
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


## Slip height for `spoken` at `width`, with or without the plate, at font size `px` (0 uses
## the current text size).
func tall_for(spoken: String, width: float, with_plate: bool, px: int = 0) -> float:
	return _rects_for(WordBox.tutor_held(spoken), width, px, with_plate)["paper"].size.y


func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN:
		return
	var rects: Dictionary[String, Rect2] = _rects()
	fit_child_in_rect(_face, rects["face"])
	fit_child_in_rect(_text, rects["words"])
	fit_child_in_rect(go_on, rects["plate"])


## Rectangles in the slip's own pixels for the face, the plate under it, the words beside
## them and the paper around them (plus "lowest", the lowest content rect).
func _rects() -> Dictionary[String, Rect2]:
	return _rects_for(_text.text, _wide, text_size(), go_on.visible)


## Lays out at the scrap's usual inset, then again using the torn edge's actual position.
func _rects_for(
	spoken: String, width: float, px: int, has_plate: bool
) -> Dictionary[String, Rect2]:
	var rects: Dictionary[String, Rect2] = _laid(spoken, width, px, has_plate, paper_inset())
	for _again: int in TORN_PASSES:
		rects = _laid(spoken, width, px, has_plate, _torn(rects))
	return rects


## Insets that put contents `tutor_pad` inside the painted torn edge beside the face and the
## lowest rect; the right edge is ragged so its inset is fixed.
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
	spoken: String, width: float, px: int, has_plate: bool, insets: Vector4
) -> Dictionary[String, Rect2]:
	var face: Rect2 = Rect2(Vector2(insets.x, insets.y), _face.get_combined_minimum_size())
	var plate_extent: Vector2 = go_on.get_combined_minimum_size()
	var column: float = maxf(face.size.x, plate_extent.x)
	var plate_x: float = insets.x + (column - plate_extent.x) / 2.0
	var plate_y: float = face.end.y + _desk.tutor_plate_gap
	var left: float = insets.x + column + _desk.tutor_face_gap
	var across: float = maxf(width - left - insets.z, 1.0)
	var words_height: float = _words_tall(spoken, across, px if px > 0 else TextSize.px(TEXT_SIZE))
	var top: float = insets.y + maxf((face.size.y - words_height) / 2.0, 0.0)
	var rects: Dictionary[String, Rect2] = {}
	rects["face"] = face
	rects["plate"] = Rect2(Vector2(plate_x, plate_y), plate_extent)
	rects["words"] = Rect2(left, top, across, words_height)
	var lowest: Rect2 = face if face.end.y >= rects["words"].end.y else rects["words"]
	if has_plate and rects["plate"].end.y > lowest.end.y:
		lowest = rects["plate"]
	rects["lowest"] = lowest
	rects["paper"] = Rect2(0.0, 0.0, width, lowest.end.y + insets.w)
	return rects


## Height of `spoken` wrapped to `across` pixels at font size `px`, matching the label.
func _words_tall(spoken: String, across: float, px: int) -> float:
	var font: Font = _text.get_theme_font("font")
	var flags: int = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
	flags |= TextServer.BREAK_ADAPTIVE
	var block_size: Vector2 = font.get_multiline_string_size(
		spoken, HORIZONTAL_ALIGNMENT_LEFT, across, px, -1, flags
	)
	var lines: int = maxi(roundi(block_size.y / font.get_height(px)), 1)
	var gaps: float = _text.get_theme_constant("line_spacing") * (lines - 1)
	return font.get_height(px) * lines + gaps


func _draw() -> void:
	_paper.draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
	if not _alarm:
		return
	RefusalMark.draw(self, _paper)
