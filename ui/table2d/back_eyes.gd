## Eye drawn on a card back. Its ink darkens as dread grows and, from
## DreadEffects.eyes_follow_at, its gaze follows the pointer (straight ahead with reduced
## motion). Draws nothing on a clean profile, away from the table or at the lowest horror
## intensity; ignores input. The lids are uneven from the first stage (see BowlGrime).
class_name BackEyes
extends Control
## The eye printed on a card back: faint ink at first, a little darker as the board's dread
## grows, and from DreadEffects.eyes_follow_at its gaze turns, slowly, toward the pointer.
## It lies over a back as drawn, a seat's or a card in flight, takes no input and draws
## nothing on a clean profile, away from the table or at the lowest horror intensity. Under
## reduced motion it looks straight ahead. Worn like every printed thing (BowlGrime): the
## lids are uneven from the first stage.

## Horror data: how much ink the eye takes and when its gaze follows the pointer.
const CONFIG: HorrorConfig = preload("res://data/horror/horror_config.tres")
## Eye width as a share of the back's width.
const WIDTH_SHARE: float = 0.62
## Eye height as a share of its width.
const HEIGHT_SHARE: float = 0.42
## Eye centre as a share of the back's size, slightly above the back's middle.
const MIDDLE: Vector2 = Vector2(0.5, 0.46)
## Number of points along each lid.
const LID_POINTS: int = 12
## Largest lid deviation from a clean curve, as a share of the eye's height: x with no wear, y
## at full wear.
const LID_STRAY: Vector2 = Vector2(0.04, 0.12)
## Iris radius as a share of the eye's height.
const IRIS: float = 0.42
## Pupil radius as a share of the iris radius.
const PUPIL: float = 0.5
## Furthest the iris can turn, as a share of the room between it and the eye corners.
const TURN: float = 0.7
## Pointer distance from the eye, in pixels, at which the gaze turns fully.
const LOOK_REACH: float = 360.0
## Below this ink alpha the eye is not drawn.
const LEAST_INK: float = 0.01
## A gaze change below this, on either axis, does not trigger a redraw.
const LOOK_STEP: float = 0.02
## An ink change below this does not trigger a redraw.
const INK_STEP: float = 0.01
## Seed for the lid jitter, so every eye has the same shape.
const SEED: int = 3307
## Group of every eye on screen, so the dread can wake them when they begin to show.
const GROUP: StringName = &"back_eyes"

## Weight the dread layers currently show the eyes at; 0 away from the table. Shared by every
## back, since the board has one dread. Set through show_weight().
static var shown: float = 0.0

var _look: Vector2 = Vector2.ZERO
var _drawn_look: Vector2 = Vector2.ZERO
var _drawn_ink: float = 0.0
var _lids: PackedVector2Array = PackedVector2Array()
## Wear the lids were last shaped for; they are reshaped when the stage or size changes.
var _shaped_wear: float = -1.0


## Sets the weight every eye shows. An eye with no ink and a centred gaze stops processing;
## the first weight that shows ink wakes every eye in `tree` (null when no eye is on screen).
static func show_weight(weight: float, tree: SceneTree) -> void:
	var was_showing: bool = BackEyes._shows(shown)
	shown = weight
	if tree != null and BackEyes._shows(weight) and not was_showing:
		tree.call_group(GROUP, "set_process", true)


## Ink alpha of an eye at `weight`: 0 at 0, the configured full ink at 1.
static func ink_for(weight: float) -> float:
	return clampf(weight, 0.0, 1.0) * CONFIG.effect_tuning.eye_ink


## True when an eye at `weight` has ink to draw or a gaze to turn.
static func _shows(weight: float) -> bool:
	return ink_for(weight) >= LEAST_INK or CONFIG.effect_tuning.follow_share(weight) > 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_to_group(GROUP)
	resized.connect(_reshape)


func _process(delta: float) -> void:
	var tuning: DreadEffects = CONFIG.effect_tuning
	var follow: float = 0.0 if UiMotion.reduced() else tuning.follow_share(shown)
	var target: Vector2 = Vector2.ZERO
	if follow > 0.0:
		var away: Vector2 = get_global_mouse_position() - global_position - size * MIDDLE
		target = (away / LOOK_REACH).limit_length(1.0) * follow
	_look = _look.move_toward(target, tuning.eyes_follow_rate * delta)
	var ink: float = ink_for(shown)
	var moved: bool = _look.distance_to(_drawn_look) >= LOOK_STEP
	if moved or absf(ink - _drawn_ink) >= INK_STEP:
		queue_redraw()
	elif not BackEyes._shows(shown) and _drawn_ink < LEAST_INK and _look == Vector2.ZERO:
		set_process(false)


## Current gaze direction, each axis -1 to 1, for tests.
func look() -> Vector2:
	return _look


## Ink alpha of the last draw, for tests.
func drawn_ink() -> float:
	return _drawn_ink


func _draw() -> void:
	_drawn_ink = ink_for(shown)
	_drawn_look = _look
	if _drawn_ink < LEAST_INK:
		return
	var wear_level: float = BowlGrime.wear()
	if wear_level != _shaped_wear:
		_shape_lids(wear_level)
	var ink: Color = Color(BowlGrime.faded(ScreenKit.INK, wear_level), _drawn_ink)
	var middle: Vector2 = size * MIDDLE
	var eye_width: float = size.x * WIDTH_SHARE
	var eye_height: float = eye_width * HEIGHT_SHARE
	draw_set_transform(middle)
	draw_polyline(_lids, ink, maxf(1.0, eye_height * 0.08), true)
	var iris: float = eye_height * IRIS
	var room: Vector2 = Vector2(eye_width / 2.0 - iris, eye_height / 2.0 - iris * 0.6) * TURN
	var iris_center: Vector2 = _look * room
	draw_arc(iris_center, iris, 0.0, TAU, 24, ink, maxf(1.0, eye_height * 0.07), true)
	draw_circle(iris_center, iris * PUPIL, ink)
	# The glint appears with the gaze and is paper-coloured, never pure white.
	var glint: float = CONFIG.effect_tuning.follow_share(shown)
	if glint > 0.0:
		var light: Color = Color(BowlGrime.aged(ScreenKit.PAPER, wear_level), _drawn_ink * glint)
		draw_circle(iris_center + Vector2(-0.35, -0.4) * iris * PUPIL, iris * 0.16, light)
	draw_set_transform(Vector2.ZERO)


func _reshape() -> void:
	_shaped_wear = -1.0
	queue_redraw()


## Builds the two lids as one closed polyline around the eye's centre, jittered with a fixed
## seed; the jitter grows with `wear_level`.
func _shape_lids(wear_level: float) -> void:
	_shaped_wear = wear_level
	var eye_width: float = size.x * WIDTH_SHARE
	var eye_height: float = eye_width * HEIGHT_SHARE
	var stray: float = eye_height * lerpf(LID_STRAY.x, LID_STRAY.y, wear_level)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED
	_lids.resize(LID_POINTS * 2 + 1)
	for index: int in LID_POINTS:
		var progress: float = float(index) / (LID_POINTS - 1)
		var x: float = lerpf(-eye_width / 2.0, eye_width / 2.0, progress)
		var lift: float = sin(PI * progress) * eye_height / 2.0
		_lids[index] = Vector2(x, -lift + rng.randf_range(-stray, stray))
		_lids[LID_POINTS * 2 - 1 - index] = Vector2(x, lift * 0.8 + rng.randf_range(-stray, stray))
	_lids[LID_POINTS * 2] = _lids[0]
