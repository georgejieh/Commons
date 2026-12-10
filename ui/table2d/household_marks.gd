class_name HouseholdMarks
extends Control
## What the brigade office has done to a household's record card (ADR 0048), laid over its
## photograph and the card's margin beside it, in the portrait's pixels, so no mark ever
## reaches the name, the cards left, the role or its placard at any text size. A hungry
## household's photograph is stamped HUNGRY in the office's dark ink at its top corner,
## under the clip; a starving one's STARVING, boxed in a second rule, and its photograph
## drained. A
## household under review has a slip clipped across its photograph's foot; one marked for
## reeducation has the vermilion stamp of a lie caught across the card's corner in its
## place. Each mark is a shape and a word of its own, so they part in grayscale; each says
## what it means when hovered. A mark is stamped on when its cause is shown, and is simply
## there with reduced motion or when the card is set straight from the run.

## Where the hunger stamp's ink did not take.
const RATION_SEED: int = 4813
## Where the rule boxing a starving household's stamp did not take.
const BOX_SEED: int = 4817
## Where the reeducation stamp's ink did not take.
const BAND_SEED: int = 4831
## Clear of the reeducation band's edges round its word, in pixels.
const BAND_PAD: Vector2 = Vector2(8.0, 4.0)
## Clear of the hunger stamp's edges round its word, in pixels: the photograph is narrow.
const RATION_PAD: Vector2 = Vector2(5.0, 3.0)
## The slip's clip, in pixels high.
const CLIP: float = 22.0
## The words' inset from the slip's left, past its clip, in pixels.
const SLIP_WORDS: float = 14.0
## Seconds a mark takes to lift once it no longer holds.
const LIFT_TIME: float = 0.2

## The stamp of a hungry household, its word boxed while starving.
var ration: Control = Control.new()
## The slip clipped on while the household is under review.
var slip: Control = Control.new()
## The vermilion stamp while it is marked for reeducation.
var stamp: Control = Control.new()

var _hunger: VillagerStates.Hunger = VillagerStates.Hunger.NONE
var _watch: VillagerStates.Watch = VillagerStates.Watch.NONE
var _drain: Control = Control.new()
## Each mark's lift while it fades, by the mark, so one that holds again keeps its ink.
var _lifts: Dictionary[Control, Tween] = {}
var _desk: DeskTop = TableDesk.DESK


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_drain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_drain.draw.connect(_draw_drain)
	add_child(_drain)
	var widest: Vector2 = Vector2.ZERO
	for key: String in ["seat.mark.word.hungry", "seat.mark.word.starving"]:
		widest = widest.max(OfficeStamp.band_size(tr(key).to_upper(), _desk.mark_type, RATION_PAD))
	var reach: Vector2 = Vector2.ONE * OfficeStamp.BOX_REACH * 2.0
	var rationed: Vector2 = _turned(widest + reach, _desk.mark_ration_tilt)
	_place(ration, Rect2(_desk.mark_ration_at - rationed / 2.0, rationed))
	ration.draw.connect(_draw_ration)
	_place(slip, _desk.mark_slip)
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


## The box a flat box takes turned by tilt.
static func _turned(flat: Vector2, tilt: float) -> Vector2:
	return Vector2(
		absf(flat.x * cos(tilt)) + absf(flat.y * sin(tilt)),
		absf(flat.x * sin(tilt)) + absf(flat.y * cos(tilt))
	)


func _place(mark: Control, box: Rect2) -> void:
	mark.position = box.position
	mark.size = box.size
	mark.pivot_offset = box.size / 2.0
	mark.mouse_filter = Control.MOUSE_FILTER_PASS
	mark.visible = false
	add_child(mark)


## Shows the household's marks for hunger and watch; animate stamps on a mark that arrives
## and lifts one that goes, where motion is allowed.
func show_marks(hunger: VillagerStates.Hunger, watch: VillagerStates.Watch, animate: bool) -> void:
	var was_hunger: VillagerStates.Hunger = _hunger
	var was_watch: VillagerStates.Watch = _watch
	_hunger = hunger
	_watch = watch
	var starving: bool = hunger == VillagerStates.Hunger.STARVING
	ration.tooltip_text = tr("seat.mark.starving" if starving else "seat.mark.hungry")
	_drain.queue_redraw()
	ration.queue_redraw()
	_hold(ration, hunger != VillagerStates.Hunger.NONE, hunger != was_hunger, animate)
	_hold(slip, watch == VillagerStates.Watch.WATCHED, watch != was_watch, animate)
	_hold(stamp, watch == VillagerStates.Watch.MARKED, watch != was_watch, animate)


## The hunger shown now.
func shown_hunger() -> VillagerStates.Hunger:
	return _hunger


## The watch shown now.
func shown_watch() -> VillagerStates.Watch:
	return _watch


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


## The photograph drained while the household is starving.
func _draw_drain() -> void:
	if _hunger != VillagerStates.Hunger.STARVING:
		return
	var keyline: Vector2 = Vector2.ONE * ClipPortrait.KEYLINE
	_drain.draw_rect(Rect2(keyline, size - keyline * 2.0), _desk.mark_drain)


## The office's word on the photograph, boxed in a second rule while starving.
func _draw_ration() -> void:
	var starving: bool = _hunger == VillagerStates.Hunger.STARVING
	var key: String = "seat.mark.word.starving" if starving else "seat.mark.word.hungry"
	var ink: Color = OfficeStamp.inked(ScreenKit.INK)
	var middle: Vector2 = ration.size / 2.0
	var tilt: float = _desk.mark_ration_tilt
	var word: String = tr(key).to_upper()
	var type_size: int = _desk.mark_type
	var box: Rect2 = OfficeStamp.band(
		ration, middle, tilt, word, type_size, ink, RATION_PAD, RATION_SEED
	)
	if starving:
		OfficeStamp.boxed(ration, middle, tilt, box, ink, BOX_SEED)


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
		slip.size.x - SLIP_WORDS - 4.0,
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
