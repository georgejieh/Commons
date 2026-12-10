class_name HouseholdMarks
extends Control
## What the brigade office has done to a household's record card (ADR 0048). A hungry
## household's card is stamped on its own paper at its top right, beside the name, in the
## office's dark ink: HUNGRY open, a ruled box with ink letters on the bare paper, and
## STARVING heavy, a solid band with pale letters, its photograph drained, so the two part
## by weight in grayscale without being read. The card lays that stamp (ration) where its
## name leaves room; the watch marks are laid over the photograph and the card's margin
## beside it, in the portrait's pixels. A household under review has a slip clipped across
## its photograph's foot, ending at the photograph's right edge and hanging off the card's
## left side; one marked for reeducation has the vermilion stamp of a lie caught across the
## card's corner in its place. No mark reaches the name, the cards left, the fan, the role
## or its placard at any text size. Each mark is a shape and a word of its own, so they part
## in grayscale; each says what it means when hovered, on the table's own slip
## (Keywords.slip). A mark is stamped on when its cause is shown, and is simply there with
## reduced motion or when the card is set straight from the run.

## Where the hunger stamp's ink did not take.
const RATION_SEED: int = 4813
## Where the reeducation stamp's ink did not take.
const BAND_SEED: int = 4831
## Clear of the reeducation band's edges round its word, in pixels.
const BAND_PAD: Vector2 = Vector2(8.0, 4.0)
## Clear of the hunger stamp's edges round its word, in pixels.
const RATION_PAD: Vector2 = Vector2(6.0, 4.0)
## Room round the hunger stamp's box for its tilt's slack and the nicks in its edge, in
## pixels.
const RATION_SLACK: float = 3.0
## The slip's clip, in pixels high.
const CLIP: float = 22.0
## The words' inset from the slip's left, past its clip, in pixels.
const SLIP_WORDS: float = 14.0
## The paper past the slip's words at its right end, in pixels.
const SLIP_END: float = 8.0
## How far a mark's tip keeps inside the board's brackets, in pixels.
const TIP_CLEAR: float = 8.0
## Seconds a mark takes to lift once it no longer holds.
const LIFT_TIME: float = 0.2

## The stamp of a hungry household, open while hungry and solid while starving: the seat
## card holds it and lays it beside the name (SeatPanel).
var ration: SlipTip = SlipTip.new()
## The slip clipped on while the household is under review.
var slip: SlipTip = SlipTip.new()
## The vermilion stamp while it is marked for reeducation.
var stamp: SlipTip = SlipTip.new()

var _hunger: VillagerStates.Hunger = VillagerStates.Hunger.NONE
var _watch: VillagerStates.Watch = VillagerStates.Watch.NONE
## Each mark's lift while it fades, by the mark, so one that holds again keeps its ink.
var _lifts: Dictionary[Control, Tween] = {}
var _desk: DeskTop = TableDesk.DESK
## The hunger stamp's type: it carries meaning, so it grows with the text size as the card's
## role words do (TextSize), where the watch marks are art that keeps its size.
var _ration_type: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_ration_type = TextSize.px(_desk.mark_type)
	var widest: Vector2 = Vector2.ZERO
	for key: String in ["seat.mark.word.hungry", "seat.mark.word.starving"]:
		widest = widest.max(OfficeStamp.band_size(tr(key).to_upper(), _ration_type, RATION_PAD))
	var rationed: Vector2 = _turned(widest, _desk.mark_ration_tilt)
	_shape(ration, Rect2(Vector2.ZERO, rationed + Vector2.ONE * RATION_SLACK * 2.0))
	ration.draw.connect(_draw_ration)
	var typed: String = tr("seat.mark.word.watched").to_upper()
	var font: Font = ScreenKit.DISPLAY_BOLD
	var words: float = font.get_string_size(typed, HORIZONTAL_ALIGNMENT_LEFT, -1, _desk.mark_type).x
	var slipped: Vector2 = Vector2(ceilf(SLIP_WORDS + words + SLIP_END), _desk.mark_slip_tall)
	_place(slip, Rect2(Vector2(0.0, _desk.mark_slip_top), slipped))
	slip.draw.connect(_draw_slip)
	var word: String = tr("seat.mark.word.marked").to_upper()
	var flat: Vector2 = OfficeStamp.band_size(word, _desk.mark_type, BAND_PAD)
	var turned: Vector2 = _turned(flat, _desk.mark_band_tilt)
	var corner: Vector2 = _desk.mark_band_corner
	_place(stamp, Rect2(Vector2(corner.x, corner.y - turned.y), turned))
	stamp.draw.connect(_draw_stamp)
	ration.tooltip_text = tr("seat.mark.hungry")
	slip.tooltip_text = tr("seat.mark.watched")
	stamp.tooltip_text = tr("seat.mark.marked")


## The slip ends at the photograph's right edge, inside the portrait's keyline, and hangs
## off past the photograph's left, and the card's, as far as its words need.
func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		slip.position.x = size.x - ClipPortrait.KEYLINE - slip.size.x


## The box a flat box takes turned by tilt.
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


## Shows the household's marks for hunger and watch; animate stamps on a mark that arrives
## and lifts one that goes, where motion is allowed.
func show_marks(hunger: VillagerStates.Hunger, watch: VillagerStates.Watch, animate: bool) -> void:
	var was_hunger: VillagerStates.Hunger = _hunger
	var was_watch: VillagerStates.Watch = _watch
	_hunger = hunger
	_watch = watch
	var starving: bool = hunger == VillagerStates.Hunger.STARVING
	ration.tooltip_text = tr("seat.mark.starving" if starving else "seat.mark.hungry")
	_drain_photograph(starving)
	ration.queue_redraw()
	_hold(ration, hunger != VillagerStates.Hunger.NONE, hunger != was_hunger, animate)
	_hold(slip, watch == VillagerStates.Watch.WATCHED, watch != was_watch, animate)
	_hold(stamp, watch == VillagerStates.Watch.MARKED, watch != was_watch, animate)


## Lays the hunger stamp on the card's paper at its top right, as a child of card's parent:
## its box ending mark_ration_right in from the right edge of paint, the card's paint in
## its own pixels, across the red rule, and its middle level with the middle of the
## capitals of named, the household's name.
func lay_ration(card: Control, named: Label, paint: Rect2) -> void:
	var holder: Control = card.get_parent_control()
	var to_holder: Transform2D = holder.get_global_transform().affine_inverse()
	var line: Rect2 = to_holder * named.get_global_rect()
	var font: Font = named.get_theme_font("font")
	var px: int = named.get_theme_font_size("font_size")
	var top: float = line.get_center().y - font.get_height(px) / 2.0
	var drop: float = WordBox.cap_drop(font, px)
	var middle: float = top + drop + (font.get_ascent(px) - drop) / 2.0
	var edge: Vector2 = to_holder * card.get_global_transform() * Vector2(paint.end.x, 0.0)
	var right: float = edge.x - _desk.mark_ration_right
	ration.position = Vector2(right - ration.size.x, middle - ration.size.y / 2.0).round()


## Has each mark's tip keep off card, the record card the marks lie on, and all above it,
## and stand under it on the board inside its brackets (TIP_CLEAR clear), on the card's
## line: the board is the glass, in the table's pixels, which are the screen's.
func keep_tips_off(card: Control) -> void:
	for mark: SlipTip in [ration, slip, stamp]:
		mark.stands_on = card
		mark.within = TableDesk.DESK.glass.grow(-TIP_CLEAR)


## The hunger shown now.
func shown_hunger() -> VillagerStates.Hunger:
	return _hunger


## The watch shown now.
func shown_watch() -> VillagerStates.Watch:
	return _watch


## The hunger stamp's type size at the text size the card was made at, for tests.
func ration_type() -> int:
	return _ration_type


## The box the hunger stamp's ink can cover on screen, its tilt and its edge's nicks in
## it: the stamp's box less the slack kept round it, for tests.
func ration_ink() -> Rect2:
	return ration.get_global_rect().grow(
		-RATION_SLACK * ration.get_global_transform().get_scale().x
	)


## Each mark showing now, by its tooltip, with its box on screen, for tests.
func shown() -> Dictionary[String, Rect2]:
	var boxes: Dictionary[String, Rect2] = {}
	for mark: Control in [ration, slip, stamp]:
		if mark.is_visible_in_tree() and mark.modulate.a > 0.5:
			boxes[mark.tooltip_text] = mark.get_global_rect()
	return boxes


func _hold(mark: Control, holds: bool, changed: bool, animate: bool) -> void:
	var moving: bool = animate and changed and not UiMotion.reduced()
	var lift: Tween = _lifts.get(mark)
	if lift != null and lift.is_valid():
		lift.kill()
	_lifts.erase(mark)
	if holds:
		var arriving: bool = not mark.visible or mark.modulate.a < 1.0
		mark.visible = true
		mark.modulate.a = 1.0
		# A hungry household's stamp that turns starving is stamped again.
		if moving and (arriving or mark == ration):
			UiMotion.stamp(mark)
		return
	if not mark.visible:
		return
	if not moving:
		mark.visible = false
		return
	lift = mark.create_tween()
	_lifts[mark] = lift
	lift.tween_property(mark, "modulate:a", 0.0, LIFT_TIME)
	lift.tween_callback(func() -> void: mark.visible = mark.modulate.a > 0.5)


## The photograph drained to a tenth of its colour or less while the household is starving
## (DeskTop.mark_drain), and shown as it is otherwise.
func _drain_photograph(starving: bool) -> void:
	var portrait: ClipPortrait = get_parent() as ClipPortrait
	if portrait == null:
		return
	var drained: Vector2 = _desk.mark_drain if starving else Vector2.ONE
	portrait.drain(drained.x, drained.y)


## The office's word on the card's paper: open while hungry, a solid band while starving.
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


## A slip of the office's paper clipped across the photograph's foot, typed with its word.
func _draw_slip() -> void:
	var worn: float = BowlGrime.wear()
	var paper: Rect2 = Rect2(Vector2.ZERO, slip.size)
	CampaignPaper.scrap(slip, paper, worn, CampaignPaper.paper(worn))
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


## The stamp of a lie caught, saying where the household goes at the Quota's end.
func _draw_stamp() -> void:
	var word: String = tr("seat.mark.word.marked").to_upper()
	var ink: Color = OfficeStamp.inked(ScreenKit.SEAL)
	var tilt: float = _desk.mark_band_tilt
	var type_size: int = _desk.mark_type
	OfficeStamp.band(stamp, stamp.size / 2.0, tilt, word, type_size, ink, BAND_PAD, BAND_SEED)
