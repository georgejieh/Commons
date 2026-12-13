class_name DiceBowl
extends Control
## The audit thrown as dice: a bowl drops onto the table, each claim's die tumbles and
## settles on the face rolled, then the bowl lifts away. Dice are tinted by seat; a die at or
## below the audit faces gets a red ring. With reduced motion the settled dice show at once.

## Number of faces on a die.
const SIDES: int = 6
## The bowl's radius when settled, in pixels.
const RADIUS: float = 190.0
## A die's side, in pixels.
const DIE: float = 70.0
## Seconds for the bowl to drop in.
const DROP: float = 0.2
## Seconds for the dice to tumble.
const ROLL: float = 0.9
## Seconds the settled dice are held.
const REST: float = 0.3
## Seconds for the audited die to hop, within the hold.
const HOP: float = 0.24
## Seconds for the bowl to lift away.
const LIFT: float = 0.2
## Factor by which the bowl starts larger as it drops in from above.
const DROP_FROM: float = 1.45
## How dark the room goes behind the bowl, 0 to 1.
const DIM: float = 0.3
## Number of face changes while a die tumbles.
const FLIPS: int = 9
## Number of bounces a die makes while it tumbles.
const BOUNCES: float = 3.5
## The bowl's white porcelain.
const PORCELAIN: Color = Color("f5f7f9")
## Glaze shading the bowl's wall.
const GLAZE: Color = Color("dfe6f0")
## Cobalt of the bowl's rim band, foot ring and flower.
const COBALT: Color = Color("1f3f8f")
## Paler cobalt of the flower and details.
const COBALT_SOFT: Color = Color("6f8cc4")
## Red of the one and four pips and of the ring around an audited die.
const PIP_RED: Color = Color("c0221a")
## Shadow under the bowl and the dice.
const SHADOW: Color = Color(0.08, 0.06, 0.04, 0.32)
## Tint of each seat's die and tag: the player ivory, seat 1 celadon, seat 2 pale indigo.
const TINTS: Dictionary[int, Color] = {
	0: Color("f3ead2"),
	1: Color("b9d6c2"),
	2: Color("b7c3e0"),
}
## Font size of the name tag at the standard text size.
const TAG_SIZE: int = 22
## Height of the name tag at the standard text size; it grows with the text.
const TAG_TALL: float = 32.0
## Pip positions on a die, as fractions of its side from the middle.
const PIPS: Dictionary[int, Array] = {
	1: [Vector2(0, 0)],
	2: [Vector2(-0.26, -0.26), Vector2(0.26, 0.26)],
	3: [Vector2(-0.26, -0.26), Vector2(0, 0), Vector2(0.26, 0.26)],
	4: [Vector2(-0.24, -0.24), Vector2(0.24, -0.24), Vector2(-0.24, 0.24), Vector2(0.24, 0.24)],
	5:
	[
		Vector2(-0.26, -0.26),
		Vector2(0.26, -0.26),
		Vector2(0, 0),
		Vector2(-0.26, 0.26),
		Vector2(0.26, 0.26)
	],
	6:
	[
		Vector2(-0.22, -0.28),
		Vector2(-0.22, 0.0),
		Vector2(-0.22, 0.28),
		Vector2(0.22, -0.28),
		Vector2(0.22, 0.0),
		Vector2(0.22, 0.28)
	],
}

## Position of the bowl's middle.
var center: Vector2 = Vector2.ZERO
## How far the bowl has dropped in, from 0 to 1. Tweened; everything is drawn from it.
var drop: float = 0.0
## How far the dice have tumbled, from 0 to 1. Tweened; the dice are drawn from it.
var tumble: float = 0.0
## How far the audited dice have hopped, from 0 to 1. Tweened; the dice are drawn from it.
var hop: float = 0.0
## How far the bowl has lifted away, from 0 to 1. Tweened; everything is drawn from it.
var lift: float = 0.0

var _seats: Array[int] = []
var _faces: Array[int] = []
var _names: Array[String] = []
var _audit_faces: int = 0
var _rolling: bool = false
var _tween: Tween = null
var _bodies: Dictionary[int, StyleBoxFlat] = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hide()


## Tint of `seat`'s die, also used wherever else the die's seat is shown.
static func tint_for(seat: int) -> Color:
	return TINTS.get(seat, TINTS[0])


## Seconds lift_away() takes.
static func lift_seconds() -> float:
	return 0.0 if UiMotion.reduced() else LIFT


## Drops the bowl in and throws one die per seat, each settling on its rolled face. `names`
## are the seats' names for the tags. Returns the seconds until the dice have settled and the
## audited ones have hopped.
func roll(seats: Array[int], rolled: Array[int], audit_faces: int, names: Array[String]) -> float:
	dismiss()
	_seats = seats.duplicate()
	_faces = rolled.duplicate()
	_names = names.duplicate()
	_audit_faces = audit_faces
	visible = true
	set_process(true)
	if UiMotion.reduced():
		drop = 1.0
		tumble = 1.0
		queue_redraw()
		return UiMotion.seconds(ROLL + REST)
	_rolling = true
	_tween = create_tween()
	_tween.tween_property(self, "drop", 1.0, DROP).set_trans(Tween.TRANS_BACK).set_ease(
		Tween.EASE_OUT
	)
	_tween.tween_property(self, "tumble", 1.0, ROLL)
	_tween.tween_callback(_settle)
	var up: PropertyTweener = _tween.tween_property(self, "hop", 1.0, HOP * 0.5)
	up.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# The die stays up for as long as it took to rise, then drops back.
	_tween.tween_interval(HOP * 0.5)
	var down: PropertyTweener = _tween.tween_property(self, "hop", 0.0, HOP * 0.5)
	down.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.tween_interval(REST - HOP)
	return DROP + ROLL + REST


## Lifts the bowl away and hides it. Returns the seconds it takes.
func lift_away() -> float:
	if not visible:
		return 0.0
	_kill()
	_settle()
	if UiMotion.reduced():
		_hide()
		return 0.0
	_tween = create_tween()
	_tween.tween_property(self, "lift", 1.0, LIFT).set_trans(Tween.TRANS_CUBIC).set_ease(
		Tween.EASE_IN
	)
	_tween.tween_callback(_hide)
	return LIFT


## Takes the bowl away at once.
func dismiss() -> void:
	_kill()
	_hide()


## True while the bowl is on screen, from its drop until it has lifted away.
func is_showing() -> bool:
	return visible


## True from the throw until the dice settle.
func is_rolling() -> bool:
	return _rolling


## The faces the dice show now, in thrown (seat) order, or empty while the bowl is away.
func faces() -> Array[int]:
	var current_faces: Array[int] = []
	if not visible:
		return current_faces
	for index: int in _faces.size():
		current_faces.append(_shown_face(index))
	return current_faces


## The seats whose die landed at or below the audit faces.
func audited_seats() -> Array[int]:
	var seats: Array[int] = []
	for index: int in _faces.size():
		if _faces[index] <= _audit_faces:
			seats.append(_seats[index])
	return seats


func _process(_delta: float) -> void:
	queue_redraw()


func _settle() -> void:
	_rolling = false
	tumble = 1.0


func _kill() -> void:
	UiMotion.end(_tween)
	_tween = null


func _hide() -> void:
	visible = false
	_rolling = false
	set_process(false)
	drop = 0.0
	tumble = 0.0
	hop = 0.0
	lift = 0.0


func _draw() -> void:
	if not visible:
		return
	var alpha: float = clampf(drop * 2.0, 0.0, 1.0) * (1.0 - lift)
	var scale_now: float = lerpf(DROP_FROM, 1.0, drop) + lift * 0.12
	var bowl_pos: Vector2 = center + Vector2(0, -40.0 * lift)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, DIM * alpha))
	_draw_bowl(bowl_pos, RADIUS * scale_now, alpha)
	for index: int in _faces.size():
		_draw_tag(index, bowl_pos, scale_now, alpha)
	for index: int in _faces.size():
		_draw_die(index, bowl_pos, scale_now, alpha)


## Draws a porcelain bowl from above: a cobalt band of pearls around the rim, a glazed wall
## shading inward, the foot ring inside and a flower at the bottom. BowlGrime ages its
## colours and lays stains, cracks and chips over it.
func _draw_bowl(bowl_pos: Vector2, radius: float, alpha: float) -> void:
	var wear_level: float = BowlGrime.wear()
	var white: Color = Color(BowlGrime.aged(PORCELAIN, wear_level), alpha)
	var blue: Color = Color(BowlGrime.aged(COBALT, wear_level * 0.6), alpha)
	var pale: Color = Color(BowlGrime.aged(COBALT_SOFT, wear_level * 0.6), alpha)
	var glaze: Color = BowlGrime.aged(GLAZE, wear_level)
	draw_circle(bowl_pos + Vector2(10, 16), radius * 1.02, Color(SHADOW, SHADOW.a * alpha))
	draw_circle(bowl_pos, radius, white)
	var band: float = radius * 0.07
	draw_arc(bowl_pos, radius * 0.92, 0.0, TAU, 96, blue, band, true)
	for index: int in 28:
		var angle: float = TAU * index / 28.0
		var pearl: Vector2 = bowl_pos + Vector2.from_angle(angle) * radius * 0.92
		draw_circle(pearl, band * 0.26, white)
	draw_arc(bowl_pos, radius * 0.855, 0.0, TAU, 96, blue, 2.0, true)
	for step: int in 6:
		var wall: float = radius * lerpf(0.84, 0.56, step / 5.0)
		draw_circle(bowl_pos, wall, Color(glaze.lerp(Color(white, 1.0), step / 5.0), alpha))
	draw_arc(bowl_pos, radius * 0.5, 0.0, TAU, 72, blue, 3.0, true)
	draw_arc(bowl_pos, radius * 0.46, 0.0, TAU, 72, pale, 1.5, true)
	for petal: int in 6:
		var spot: Vector2 = bowl_pos + Vector2.from_angle(TAU * petal / 6.0) * radius * 0.11
		draw_circle(spot, radius * 0.065, Color(pale, alpha * 0.8))
	draw_circle(bowl_pos, radius * 0.05, blue)
	BowlGrime.bowl(self, bowl_pos, radius, alpha, wear_level)
	var shine: Color = Color(1, 1, 1, (0.5 - 0.35 * wear_level) * alpha)
	draw_arc(bowl_pos, radius * 0.97, PI * 1.08, PI * 1.55, 32, shine, 4.0, true)


## Where a die comes to rest: the first left of the bowl's middle, the next right of it.
func _rest_at(index: int, bowl_pos: Vector2, scale_now: float) -> Vector2:
	var side: float = -1.0 if index % 2 == 0 else 1.0
	return bowl_pos + Vector2(side * 0.3, 0.04 * side) * RADIUS * scale_now


## Where a die is thrown in from: the first from the lower left, the next from the upper right.
func _thrown_from(index: int, bowl_pos: Vector2, scale_now: float) -> Vector2:
	var side: float = -1.0 if index % 2 == 0 else 1.0
	return bowl_pos + Vector2(side * 1.05, -side * 0.8) * RADIUS * scale_now


## Draws a die flying in high, bouncing lower each time around the bowl, turning as it goes
## and coming to rest slightly askew.
func _draw_die(index: int, bowl_pos: Vector2, scale_now: float, alpha: float) -> void:
	var rest_pos: Vector2 = _rest_at(index, bowl_pos, scale_now)
	var from_pos: Vector2 = _thrown_from(index, bowl_pos, scale_now)
	var progress: float = clampf(tumble, 0.0, 1.0)
	var eased: float = 1.0 - pow(1.0 - progress, 3.0)
	var path: Vector2 = from_pos.lerp(rest_pos, eased)
	var across: Vector2 = (rest_pos - from_pos).orthogonal().normalized()
	path += across * sin(progress * PI * 2.0) * RADIUS * 0.22 * (1.0 - progress)
	var height: float = absf(sin(progress * PI * BOUNCES)) * pow(1.0 - progress, 1.5) * 0.55
	var audited: bool = _faces[index] <= _audit_faces
	var lifted: float = hop if audited else 0.0
	var side: float = -1.0 if index % 2 == 0 else 1.0
	var angle: float = side * ((1.0 - eased) * TAU * 2.0 + 0.12)
	var die_scale: float = (1.0 + height + lifted * 0.14) * scale_now
	var die_pos: Vector2 = path + Vector2(0, -lifted * 14.0)
	var shade: float = alpha * (1.0 - height * 0.6)
	draw_circle(path + Vector2(6, 10) * (1.0 + height * 3.0), DIE * 0.5, Color(SHADOW, shade))
	draw_set_transform(die_pos, angle, Vector2.ONE * die_scale)
	var half: Vector2 = Vector2.ONE * DIE / 2.0
	var body: StyleBoxFlat = _body(_seats[index], alpha)
	draw_style_box(body, Rect2(-half, half * 2.0))
	_draw_pips(_shown_face(index), alpha)
	BowlGrime.die(self, DIE, alpha, BowlGrime.wear(), index)
	draw_set_transform(Vector2.ZERO, 0.0)
	if audited and tumble >= 1.0:
		var ring: Color = Color(ScreenKit.RED, alpha)
		draw_arc(die_pos, DIE * 0.86 * scale_now, 0.0, TAU, 48, ring, 5.0, true)


## The 1 and the 4 are red, as on Chinese dice; the 1 is one large pip.
func _draw_pips(face: int, alpha: float) -> void:
	var is_red: bool = face == 1 or face == 4
	var radius: float = DIE * (0.17 if face == 1 else 0.085)
	var ink: Color = Color(PIP_RED if is_red else ScreenKit.INK, alpha)
	for place: Vector2 in PIPS.get(face, []):
		draw_circle(place * DIE, radius, ink)
	if face == 1 and BowlGrime.watching():
		BowlGrime.eye(self, radius, alpha)


## Draws the seat's name on a tag of its tint, below where its die rests.
func _draw_tag(index: int, bowl_pos: Vector2, scale_now: float, alpha: float) -> void:
	var font: Font = ScreenKit.DISPLAY_BOLD
	var text: String = _names[index] if index < _names.size() else ""
	if text.is_empty():
		return
	var tag_px: int = TextSize.px(TAG_SIZE)
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_px).x
	var tag_pos: Vector2 = _rest_at(index, bowl_pos, scale_now) + Vector2(0, DIE * 0.95 * scale_now)
	var tall: float = TAG_TALL + tag_px - TAG_SIZE
	var box: Rect2 = Rect2(
		tag_pos - Vector2(width / 2.0 + 12.0, tall / 2.0), Vector2(width + 24.0, tall)
	)
	var tag_alpha: float = alpha * clampf(tumble * 3.0, 0.0, 1.0)
	var paper: Color = BowlGrime.aged(tint_for(_seats[index]), BowlGrime.wear())
	draw_style_box(
		PaperCut.slip(Color(paper, tag_alpha), Color(ScreenKit.INK, tag_alpha * 0.6), 2), box
	)
	var baseline: Vector2 = tag_pos + Vector2(-width / 2.0, tag_px * 0.36)
	var ink: Color = Color(ScreenKit.INK, tag_alpha)
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_px, ink)


## The face a die shows: changing fast as it is thrown and slower as it settles, then the
## rolled face.
func _shown_face(index: int) -> int:
	var rolled_face: int = _faces[index]
	if tumble >= 1.0:
		return rolled_face
	var flip: int = floori(FLIPS * (1.0 - pow(1.0 - tumble, 2.0)))
	var face_offset: int = ((FLIPS - flip) * 5 + flip * flip + index * 2) % SIDES
	return (rolled_face - 1 + maxi(face_offset, 1)) % SIDES + 1


## A die's body in its seat's tint at `alpha`. One box per seat, recoloured as it is drawn.
func _body(seat: int, alpha: float) -> StyleBoxFlat:
	if not _bodies.has(seat):
		var new_body: StyleBoxFlat = StyleBoxFlat.new()
		new_body.set_corner_radius_all(int(DIE * 0.2))
		new_body.set_border_width_all(3)
		new_body.anti_aliasing = true
		_bodies[seat] = new_body
	var body: StyleBoxFlat = _bodies[seat]
	var bone: Color = BowlGrime.aged(tint_for(seat), BowlGrime.wear())
	body.bg_color = Color(bone, alpha)
	body.border_color = Color(bone.darkened(0.45), alpha)
	return body
