class_name TutorialGlow
extends Control
## Gold glow around a tutorial step's target that has no glow of its own, drawn around the
## outline and never over it. Targets with their own glow use that instead (see `framed`).
## It grows patchy with wear, stays still with reduced motion and ignores input.

## Number of points across the glow's reach that its patchiness is sampled at.
const PATCHES: int = 8
## Width of each ring of the glow, in pixels.
const BAND: float = 1.0
## The most a ring's strength may fall from the ring inside it.
const STEP_MOST: float = 0.03
## Corner radius of the glow past its reach, in pixels.
const CORNER: float = 6.0
## Seconds the glow takes to close in on a new target.
const SWELL: float = 0.3
## How far out the glow starts, in pixels, when it has just moved to a new target.
const SWELL_BY: float = 18.0
## How deep the glow gutters per corruption stage.
const GUTTER_PER_STAGE: float = 0.05
## Two sets of rectangles count as the same while no corner has moved more than this.
const SAME: float = 3.0
## Seed for the glow's patchiness, so the same frame is always drawn.
const SEED: int = 4409

## 1 when the glow has just moved, falling to 0 as it closes in.
var swell: float = 0.0
## False while the lit target has its own glow, so nothing is drawn around it.
var framed: bool = true:
	set(value):
		if value != framed:
			framed = value
			queue_redraw()
## True while the target is on cream paper: the glow uses the paper's amber
## (StoreRoom.glow_paper_color), since the desk's gold matches the paper.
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


## Lights the given screen-space rectangles; an empty array turns the glow off.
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


## The rectangles lit now; empty while the glow is off.
func lit() -> Array[Rect2]:
	return _rects if visible else ([] as Array[Rect2])


## The glow colour: the desk's gold, or the paper's amber when `on_paper`.
func color() -> Color:
	return RoomKit.ROOM.glow_paper_color if on_paper else RoomKit.ROOM.glow_color


## The rectangle that encloses every lit rectangle, or an empty rect when none is lit.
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
		var previous: Rect2 = _rects[index]
		var corner_gap: float = maxf(
			lit_now[index].position.distance_to(previous.position),
			lit_now[index].end.distance_to(previous.end)
		)
		if corner_gap > SAME:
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
	var is_still: bool = UiMotion.reduced()
	var breath: float = 1.0
	if not is_still:
		var swing: float = 0.5 + 0.5 * cos(_time * TAU / room.glow_call_breath)
		breath = lerpf(room.glow_call_low, 1.0, swing)
	# Gutter: the light briefly dims, more often at later corruption stages.
	var gutter: float = 0.0
	if not is_still and stage > 0:
		gutter = GUTTER_PER_STAGE * stage * maxf(0.0, sin(_time * 23.0) * sin(_time * 7.3))
	var shine: float = clampf(1.0 - swell * 0.6 - gutter, 0.0, 1.0) * breath
	for index: int in _rects.size():
		_outline(_rects[index].grow(SWELL_BY * maxf(swell, 0.0)), shine, SEED + index)


# Draws one ring per pixel of reach around `rect`, each with its ring_strengths value.
func _outline(rect: Rect2, shine: float, patch_seed: int) -> void:
	var glow_colour: Color = color()
	var strengths: PackedFloat32Array = TutorialGlow.ring_strengths(patch_seed)
	for ring: int in strengths.size():
		var offset: float = ring * BAND
		_ring.border_color = Color(glow_colour, strengths[ring] * shine)
		_ring.set_border_width_all(int(BAND))
		_ring.set_corner_radius_all(int(offset + CORNER))
		draw_style_box(_ring, rect.grow(offset + BAND))


## How far the glow reaches past the outline, in pixels: the plates' reach, as when called.
static func reach() -> float:
	return RoomKit.ROOM.glow_reach * RoomKit.ROOM.glow_call_reach


## The glow's strength `distance` pixels out from the outline, before patchiness: the
## plates' rings (StoreRoom.glow_rings) interpolated over the reach, and 0 past it.
static func falloff(distance: float) -> float:
	var room: StoreRoom = RoomKit.ROOM
	var max_reach: float = reach()
	if distance > max_reach:
		return 0.0
	var steps: int = room.glow_rings.size() - 1
	var along: float = (distance / max_reach * PATCHES - 0.5) / (PATCHES - 1)
	var ring_pos: float = clampf(along, 0.0, 1.0) * steps
	var low: int = floori(ring_pos)
	var high: int = mini(low + 1, steps)
	return lerpf(room.glow_rings[low], room.glow_rings[high], ring_pos - low)


## Each ring's strength, nearest first: the falloff made patchy by the wear
## (GlowFalloff.patches, seeded by `patch_seed`), eased between its PATCHES points, and never
## stronger than the ring inside it nor more than STEP_MOST weaker. Past the reach it fades
## at that rate, so the glow ends smoothly.
static func ring_strengths(patch_seed: int) -> PackedFloat32Array:
	var strongest: float = maxf(RoomKit.ROOM.glow_rings[0], 0.01)
	var patch: PackedFloat32Array = GlowFalloff.patches(patch_seed, PATCHES)
	var strengths: PackedFloat32Array = PackedFloat32Array()
	var count: int = ceili((reach() + strongest / STEP_MOST) / BAND)
	for ring: int in count:
		var distance: float = (ring + 0.5) * BAND
		var patch_pos: float = clampf(distance / reach() * PATCHES - 0.5, 0.0, PATCHES - 1.0)
		var low: int = floori(patch_pos)
		var high: int = mini(low + 1, PATCHES - 1)
		var eased: float = lerpf(patch[low], patch[high], smoothstep(0.0, 1.0, patch_pos - low))
		var strength: float = TutorialGlow.falloff(distance) * eased
		if not strengths.is_empty():
			var inside: float = strengths[strengths.size() - 1]
			strength = clampf(strength, inside - STEP_MOST, inside)
		if strength <= 0.0:
			break
		strengths.append(strength)
	return strengths
