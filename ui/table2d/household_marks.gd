class_name HouseholdMarks
extends Control
## What the brigade office has done to a household's record card (ADR 0048), laid over its
## photograph and the card's margin beside it, in the portrait's pixels, so no mark ever
## reaches the name, the cards left, the role or its placard at any text size. A hungry
## household's card carries a round stamp of an empty bowl in the office's dark ink; a
## starving one's has that stamp struck through by a second, and its photograph drained. A
## household under review has a slip clipped across its photograph's foot; one marked for
## reeducation has the vermilion stamp of a lie caught across the card's corner in its
## place. Each mark is a shape and a word of its own, so they part in grayscale; each says
## what it means when hovered. A mark is stamped on when its cause is shown, and is simply
## there with reduced motion or when the card is set straight from the run.

## Where the hunger stamp's ink did not take.
const BOWL_SEED: int = 4813
## Where the second stamp's ink did not take, striking a starving household's bowl.
const STRIKE_SEED: int = 4817
## Where the reeducation stamp's ink did not take.
const BAND_SEED: int = 4831
## Clear of the reeducation band's edges round its word, in pixels.
const BAND_PAD: Vector2 = Vector2(8.0, 4.0)
## The slip's clip, in pixels high.
const CLIP: float = 22.0
## The words' inset from the slip's left, past its clip, in pixels.
const SLIP_WORDS: float = 14.0
## Seconds a mark takes to lift once it no longer holds.
const LIFT_TIME: float = 0.2

## The round stamp of an empty bowl, struck through while starving.
var bowl: Control = Control.new()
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
	var radius: float = _desk.mark_bowl_radius
	_place(bowl, Rect2(_desk.mark_bowl_at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0))
	bowl.draw.connect(_draw_bowl)
	_place(slip, _desk.mark_slip)
	slip.draw.connect(_draw_slip)
	var word: String = tr("seat.mark.word.marked").to_upper()
	var flat: Vector2 = OfficeStamp.band_size(word, _desk.mark_type, BAND_PAD)
	var tilt: float = _desk.mark_band_tilt
	var turned: Vector2 = Vector2(
		absf(flat.x * cos(tilt)) + absf(flat.y * sin(tilt)),
		absf(flat.x * sin(tilt)) + absf(flat.y * cos(tilt))
	)
	var corner: Vector2 = _desk.mark_band_corner
	_place(stamp, Rect2(Vector2(corner.x, corner.y - turned.y), turned))
	stamp.draw.connect(_draw_stamp)
	bowl.tooltip_text = tr("seat.mark.hungry")
	slip.tooltip_text = tr("seat.mark.watched")
	stamp.tooltip_text = tr("seat.mark.marked")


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
	bowl.tooltip_text = tr("seat.mark.starving" if starving else "seat.mark.hungry")
	_drain.queue_redraw()
	bowl.queue_redraw()
	_hold(bowl, hunger != VillagerStates.Hunger.NONE, hunger != was_hunger, animate)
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
	for mark: Control in [bowl, slip, stamp]:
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
		# A bowl that turns starving is struck again.
		if moving and (arriving or mark == bowl):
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


## A round stamp with an empty bowl in it, struck through while starving.
func _draw_bowl() -> void:
	var ink: Color = OfficeStamp.inked(ScreenKit.INK)
	var middle: Vector2 = bowl.size / 2.0
	var radius: float = _desk.mark_bowl_radius
	OfficeStamp.ring(bowl, middle, radius, -0.18, ink, BOWL_SEED)
	var wide: float = radius * 0.62
	var rim: float = -radius * 0.08
	# The bowl's rim, its body below it and its foot, with nothing in it.
	bowl.draw_line(Vector2(-wide, rim), Vector2(wide, rim), ink, OfficeStamp.RULE * 1.2, true)
	bowl.draw_arc(Vector2(0.0, rim), wide, 0.0, PI, 16, ink, OfficeStamp.RULE * 1.4, true)
	var foot: float = rim + wide + OfficeStamp.RULE
	bowl.draw_line(
		Vector2(-wide * 0.35, foot), Vector2(wide * 0.35, foot), ink, OfficeStamp.RULE * 1.4, true
	)
	OfficeStamp.end(bowl)
	if _hunger == VillagerStates.Hunger.STARVING:
		OfficeStamp.strike(bowl, middle, radius * 1.05, 0.62, ink, STRIKE_SEED)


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
