class_name TutorialGlow
extends Control
## The arrival's light on what a step asks for where the thing has no glow of its own (ADR
## 0026, amended by ADR 0046): the soft gold glow the desk's plates wear when they are
## ready, following the thing's outline at the same reach and softness, breathing as a
## called glow does, and drawn round the outline, never over the thing. A thing that has
## its own glow (a control on the desk, a card in the hand, a prop on the shelf, the door)
## is called to by it instead (RoomGlow.call_out), and then this draws nothing (framed),
## so one light shows. The light swells once when it moves to a new thing and comes back
## to rest; under reduced motion it stands still. It grows patchy with the wear, as the
## plates' glow does, and at later corruption stages it gutters. It takes no input.

## How many rings the light is drawn in, out from the outline.
const RINGS: int = 8
## How round the light's corners are past its reach, in pixels.
const CORNER: float = 6.0
## Moving to a new thing: seconds the light takes to close in.
const SWELL: float = 0.3
## How much further out the light stands when it has just moved to a new thing.
const SWELL_BY: float = 18.0
## How deep the lamp gutters per corruption stage.
const GUTTER_PER_STAGE: float = 0.05
## Two sets of things are the same while no corner has moved further than this.
const SAME: float = 3.0
## The seed of the light's unevenness, so the same frame is drawn every time.
const SEED: int = 4409

## 1 when the light has just moved, falling to 0 as the frame closes in.
var swell: float = 0.0
## False while what is lit lights itself: nothing is drawn round it.
var framed: bool = true
## True while what is lit lies on cream paper: the light is drawn in the paper's amber
## (StoreRoom.glow_paper_color), since the desk's gold is the paper's own colour.
var on_paper: bool = false:
	set(value):
		if value != on_paper:
			on_paper = value
			queue_redraw()

var _rects: Array[Rect2] = []
var _time: float = 0.0
var _closing: Tween = null
var _ring: StyleBoxFlat = StyleBoxFlat.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_ring.draw_center = false
	_ring.anti_aliasing = true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Lights these things, given in screen space; none puts the light out.
func light(rects: Array[Rect2]) -> void:
	var lit_now: Array[Rect2] = []
	for rect: Rect2 in rects:
		if rect.has_area():
			lit_now.append(rect)
	if lit_now.is_empty():
		_rects = lit_now
		visible = false
		return
	var moved: bool = not visible or not _same(lit_now)
	_rects = lit_now
	visible = true
	if moved:
		_close_in()
		queue_redraw()


## The things lit now, and the box that holds them all; nothing while the light is out.
func lit() -> Array[Rect2]:
	return _rects if visible else ([] as Array[Rect2])


## The colour the light is drawn in now: the desk's gold, or the paper's amber.
func color() -> Color:
	return RoomKit.ROOM.glow_paper_color if on_paper else RoomKit.ROOM.glow_color


## The box that holds every thing lit now, or an empty box while none is.
func lit_area() -> Rect2:
	var area: Rect2 = Rect2()
	for rect: Rect2 in lit():
		area = rect if not area.has_area() else area.merge(rect)
	return area


func _process(delta: float) -> void:
	if visible and not UiMotion.reduced():
		_time += delta
		queue_redraw()


func _same(lit_now: Array[Rect2]) -> bool:
	if lit_now.size() != _rects.size():
		return false
	for index: int in lit_now.size():
		var was: Rect2 = _rects[index]
		var apart: float = maxf(
			lit_now[index].position.distance_to(was.position),
			lit_now[index].end.distance_to(was.end)
		)
		if apart > SAME:
			return false
	return true


func _close_in() -> void:
	Audio.fill(AudioEvents.MOTION_PULSE)
	if _closing != null and _closing.is_valid():
		_closing.kill()
	if UiMotion.reduced():
		swell = 0.0
		return
	swell = 1.0
	_closing = create_tween()
	_closing.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_closing.tween_property(self, "swell", 0.0, SWELL)


func _draw() -> void:
	if not framed:
		return
	var room: StoreRoom = RoomKit.ROOM
	var stage: int = ArtStages.art_stage()
	var still: bool = UiMotion.reduced()
	var breath: float = 1.0
	if not still:
		var swing: float = 0.5 + 0.5 * cos(_time * TAU / room.glow_call_breath)
		breath = lerpf(room.glow_call_low, 1.0, swing)
	# A lamp that gutters: the light drops for a moment, more often at later stages.
	var gutter: float = 0.0
	if not still and stage > 0:
		gutter = GUTTER_PER_STAGE * stage * maxf(0.0, sin(_time * 23.0) * sin(_time * 7.3))
	var shine: float = clampf(1.0 - swell * 0.6 - gutter, 0.0, 1.0) * breath
	for index: int in _rects.size():
		_outline(_rects[index].grow(SWELL_BY * maxf(swell, 0.0)), shine, SEED + index)


## The plates' glow round rect's outline: rings out to the called reach, each as strong
## as the plates' ring that far out, each a little weaker or stronger as the wear makes
## the light patchy.
func _outline(rect: Rect2, shine: float, seeded: int) -> void:
	var room: StoreRoom = RoomKit.ROOM
	var reach: float = room.glow_reach * room.glow_call_reach
	var band: float = ceilf(reach / RINGS)
	var copies: Array[Vector3] = RoomGlow.copies_for(seeded)
	var strongest: float = room.glow_rings[0]
	var gold: Color = color()
	for ring: int in RINGS:
		var out: float = reach * (ring + 0.5) / RINGS
		var at: float = (room.glow_rings.size() - 1) * float(ring) / (RINGS - 1)
		var low: int = floori(at)
		var high: int = mini(low + 1, room.glow_rings.size() - 1)
		var strength: float = lerpf(room.glow_rings[low], room.glow_rings[high], at - low)
		# The copies' unevenness, one a ring, as the plates' glow is patchy round its thing.
		strength *= copies[ring % copies.size()].z / maxf(strongest, 0.01)
		_ring.border_color = Color(gold, strength * shine)
		_ring.set_border_width_all(int(band))
		_ring.set_corner_radius_all(int(out + CORNER))
		draw_style_box(_ring, rect.grow(out + band / 2.0))
