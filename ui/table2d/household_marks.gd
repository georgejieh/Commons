class_name HouseholdMarks
extends Control
## Marks the brigade office puts on a household's record card: a hunger stamp (open box for
## HUNGRY, solid band for STARVING, which also drains the photograph), a slip for a household
## under review, and a stamp for one marked for reeducation. Each differs in shape and word,
## so they read in grayscale, and each has a tooltip. Marks stamp on with animation unless
## motion is reduced.

## Seed for the hunger stamp's ink gaps.
const RATION_SEED: int = 4813
## Seed for the reeducation stamp's ink gaps.
const BAND_SEED: int = 4831
## Padding around the reeducation band's word, in pixels.
const BAND_PAD: Vector2 = Vector2(8.0, 4.0)
## Padding around the hunger stamp's word, in pixels.
const RATION_PAD: Vector2 = Vector2(6.0, 4.0)
## Extra margin around the hunger stamp's box for its tilt and edge nicks, in pixels.
const RATION_SLACK: float = 3.0
## Height of the slip's clip, in pixels.
const CLIP: float = 22.0
## Offset of the slip's text from its left edge, past the clip, in pixels.
const SLIP_WORDS: float = 14.0
## Paper left after the slip's text at its right end, in pixels.
const SLIP_END: float = 8.0
## Distance a mark's tip keeps inside the board's brackets, in pixels.
const TIP_CLEAR: float = 8.0
## Seconds a mark takes to fade out once it no longer applies.
const LIFT_TIME: float = 0.2

## The hunger stamp, open while hungry and solid while starving; SeatPanel places it.
var ration: SlipTip = SlipTip.new()
## The slip shown while the household is under review.
var slip: SlipTip = SlipTip.new()
## The stamp shown while the household is marked for reeducation.
var stamp: SlipTip = SlipTip.new()

var _hunger: VillagerStates.Hunger = VillagerStates.Hunger.NONE
var _watch: VillagerStates.Watch = VillagerStates.Watch.NONE
## The fade-out tween of each mark, so a mark that applies again can cancel it.
var _lifts: Dictionary[Control, Tween] = {}
var _desk: DeskTop = TableDesk.DESK
## Font size of the hunger stamp; it scales with the text size, unlike the watch marks.
var _ration_type: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_ration_type = TextSize.px(_desk.mark_type)
	var widest: Vector2 = Vector2.ZERO
	for key: String in ["seat.mark.word.hungry", "seat.mark.word.starving"]:
		widest = widest.max(OfficeStamp.band_size(tr(key).to_upper(), _ration_type, RATION_PAD))
	var ration_size: Vector2 = _turned(widest, _desk.mark_ration_tilt)
	_shape(ration, Rect2(Vector2.ZERO, ration_size + Vector2.ONE * RATION_SLACK * 2.0))
	ration.draw.connect(_draw_ration)
	var watched_word: String = tr("seat.mark.word.watched").to_upper()
	var font: Font = ScreenKit.DISPLAY_BOLD
	var text_width: float = (
		font.get_string_size(watched_word, HORIZONTAL_ALIGNMENT_LEFT, -1, _desk.mark_type).x
	)
	var slip_size: Vector2 = Vector2(
		ceilf(SLIP_WORDS + text_width + SLIP_END), _desk.mark_slip_tall
	)
	_place(slip, Rect2(Vector2(0.0, _desk.mark_slip_top), slip_size))
	slip.draw.connect(_draw_slip)
	var word: String = tr("seat.mark.word.marked").to_upper()
	var flat_size: Vector2 = OfficeStamp.band_size(word, _desk.mark_type, BAND_PAD)
	var turned_size: Vector2 = _turned(flat_size, _desk.mark_band_tilt)
	var corner: Vector2 = _desk.mark_band_corner
	_place(stamp, Rect2(Vector2(corner.x, corner.y - turned_size.y), turned_size))
	stamp.draw.connect(_draw_stamp)
	ration.tooltip_text = tr("seat.mark.hungry")
	slip.tooltip_text = tr("seat.mark.watched")
	stamp.tooltip_text = tr("seat.mark.marked")


# Keep the slip's right end on the portrait's keyline; it extends left as far as its text needs.
func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		slip.position.x = size.x - ClipPortrait.KEYLINE - slip.size.x


## Size of the bounding box of a `flat` box rotated by `tilt` radians.
static func _turned(flat: Vector2, tilt: float) -> Vector2:
	return Vector2(
		absf(flat.x * cos(tilt)) + absf(flat.y * sin(tilt)),
		absf(flat.x * sin(tilt)) + absf(flat.y * cos(tilt))
	)


func _place(mark: Control, box: Rect2) -> void:
	_shape(mark, box)
	add_child(mark)


func _shape(mark: Control, box: Rect2) -> void:
	mark.position = box.position
	mark.size = box.size
	mark.pivot_offset = box.size / 2.0
	mark.mouse_filter = Control.MOUSE_FILTER_PASS
	mark.visible = false


## Shows the marks for `hunger` and `watch`. With `animate`, a new mark stamps on and a
## removed one fades out, unless motion is reduced.
func show_marks(hunger: VillagerStates.Hunger, watch: VillagerStates.Watch, animate: bool) -> void:
	var previous_hunger: VillagerStates.Hunger = _hunger
	var previous_watch: VillagerStates.Watch = _watch
	_hunger = hunger
	_watch = watch
	var starving: bool = hunger == VillagerStates.Hunger.STARVING
	ration.tooltip_text = tr("seat.mark.starving" if starving else "seat.mark.hungry")
	_drain_photograph(starving)
	ration.queue_redraw()
	_hold(ration, hunger != VillagerStates.Hunger.NONE, hunger != previous_hunger, animate)
	_hold(slip, watch == VillagerStates.Watch.WATCHED, watch != previous_watch, animate)
	_hold(stamp, watch == VillagerStates.Watch.MARKED, watch != previous_watch, animate)


## Positions the hunger stamp at the card's top right, in the coordinates of `card`'s parent.
## It ends `mark_ration_right` inside the right edge of `paint_rect` (the card's paint area,
## in card pixels) and is vertically centred on the capitals of `name_label`.
func lay_ration(card: Control, name_label: Label, paint_rect: Rect2) -> void:
	var holder: Control = card.get_parent_control()
	var to_holder: Transform2D = holder.get_global_transform().affine_inverse()
	var line: Rect2 = to_holder * name_label.get_global_rect()
	var font: Font = name_label.get_theme_font("font")
	var px: int = name_label.get_theme_font_size("font_size")
	var text_top: float = line.get_center().y - font.get_height(px) / 2.0
	var cap_gap: float = WordBox.cap_drop(font, px)
	var cap_middle: float = text_top + cap_gap + (font.get_ascent(px) - cap_gap) / 2.0
	var edge: Vector2 = to_holder * card.get_global_transform() * Vector2(paint_rect.end.x, 0.0)
	var stamp_right: float = edge.x - _desk.mark_ration_right
	ration.position = Vector2(stamp_right - ration.size.x, cap_middle - ration.size.y / 2.0).round()


## Sets each mark's tooltip tip to stay clear of `card` (the record card the marks lie on)
## and within the board's glass rect, inset by TIP_CLEAR.
func keep_tips_off(card: Control) -> void:
	for mark: SlipTip in [ration, slip, stamp]:
		mark.stands_on = card
		mark.within = TableDesk.DESK.glass.grow(-TIP_CLEAR)


## The hunger level currently shown.
func shown_hunger() -> VillagerStates.Hunger:
	return _hunger


## The watch state currently shown.
func shown_watch() -> VillagerStates.Watch:
	return _watch


## Font size of the hunger stamp, for tests.
func ration_type() -> int:
	return _ration_type


## Screen rect the hunger stamp's ink can cover: its box less the slack margin, for tests.
func ration_ink() -> Rect2:
	return ration.get_global_rect().grow(
		-RATION_SLACK * ration.get_global_transform().get_scale().x
	)


## Screen rect of each visible mark, keyed by its tooltip, for tests.
func shown() -> Dictionary[String, Rect2]:
	var boxes: Dictionary[String, Rect2] = {}
	for mark: Control in [ration, slip, stamp]:
		if mark.is_visible_in_tree() and mark.modulate.a > 0.5:
			boxes[mark.tooltip_text] = mark.get_global_rect()
	return boxes


func _hold(mark: Control, is_held: bool, has_changed: bool, animate: bool) -> void:
	var is_animated: bool = animate and has_changed and not UiMotion.reduced()
	var lift: Tween = _lifts.get(mark)
	if lift != null and lift.is_valid():
		lift.kill()
	_lifts.erase(mark)
	if is_held:
		var is_arriving: bool = not mark.visible or mark.modulate.a < 1.0
		mark.visible = true
		mark.modulate.a = 1.0
		# A hungry household's stamp that turns starving is stamped again.
		if is_animated and (is_arriving or mark == ration):
			UiMotion.stamp(mark)
		return
	if not mark.visible:
		return
	if not is_animated:
		mark.visible = false
		return
	lift = mark.create_tween()
	_lifts[mark] = lift
	lift.tween_property(mark, "modulate:a", 0.0, LIFT_TIME)
	lift.tween_callback(func() -> void: mark.visible = mark.modulate.a > 0.5)


## Drains the photograph's colour (DeskTop.mark_drain) while starving; restores it otherwise.
func _drain_photograph(starving: bool) -> void:
	var portrait: ClipPortrait = get_parent() as ClipPortrait
	if portrait == null:
		return
	var drain_levels: Vector2 = _desk.mark_drain if starving else Vector2.ONE
	portrait.drain(drain_levels.x, drain_levels.y)


## Draws the hunger stamp: an open box while hungry, a solid band while starving.
func _draw_ration() -> void:
	var starving: bool = _hunger == VillagerStates.Hunger.STARVING
	var key: String = "seat.mark.word.starving" if starving else "seat.mark.word.hungry"
	var ink: Color = OfficeStamp.inked(ScreenKit.INK)
	var middle: Vector2 = ration.size / 2.0
	var tilt: float = _desk.mark_ration_tilt
	var word: String = tr(key).to_upper()
	var type_size: int = _ration_type
	var stamped: Callable = OfficeStamp.band if starving else OfficeStamp.open
	stamped.call(ration, middle, tilt, word, type_size, ink, RATION_PAD, RATION_SEED)


## Draws the review slip with its word.
func _draw_slip() -> void:
	var wear_amount: float = BowlGrime.wear()
	var paper: Rect2 = Rect2(Vector2.ZERO, slip.size)
	CampaignPaper.scrap(slip, paper, wear_amount, CampaignPaper.paper(wear_amount))
	slip.draw_rect(paper, Color(ScreenKit.PAPER_EDGE, 0.6), false, 1.0)
	var font: Font = ScreenKit.DISPLAY_BOLD
	var word: String = tr("seat.mark.word.watched").to_upper()
	var type_size: int = _desk.mark_type
	var drop: float = font.get_ascent(type_size) - font.get_descent(type_size)
	var baseline: float = (slip.size.y + drop) / 2.0
	slip.draw_string(
		font,
		Vector2(SLIP_WORDS, baseline),
		word,
		HORIZONTAL_ALIGNMENT_LEFT,
		slip.size.x - SLIP_WORDS,
		type_size,
		OfficeStamp.inked(ScreenKit.INK)
	)
	RailSlip.clip(slip.get_canvas_item(), Vector2(CLIP * 0.3, CLIP * 0.45), CLIP)


## Draws the reeducation stamp.
func _draw_stamp() -> void:
	var word: String = tr("seat.mark.word.marked").to_upper()
	var ink: Color = OfficeStamp.inked(ScreenKit.SEAL)
	var tilt: float = _desk.mark_band_tilt
	var type_size: int = _desk.mark_type
	OfficeStamp.band(stamp, stamp.size / 2.0, tilt, word, type_size, ink, BAND_PAD, BAND_SEED)
