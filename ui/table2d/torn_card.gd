class_name TornCard
extends Control
## The Plot Seized beat: the destroyed plot card is shown on the cut-in band beside its
## words, tilted with the band, then tears in two along a ragged line and the halves part by
## PART along the band. Each half is a masked copy of the card face. The card stays within the
## room the band gives it and leaves with the banner. With reduced motion it appears already
## torn and still.

## The card view scene each half is made from.
const CARD_SCENE: PackedScene = preload("res://ui/cards/card_view.tscn")
## Seconds the whole card is held before it tears.
const SHOW_TIME: float = 0.5
## Seconds the halves take to part.
const TEAR_TIME: float = 0.3
## The gap the halves part by, in the card's own pixels.
const PART: float = 28.0
## How many teeth the torn edge has.
const TEETH: int = 9
## How far a tooth of the torn edge juts, in pixels.
const TOOTH: float = 7.0

var _halves: Array[Control] = []
var _faces: Array[CardView] = []
var _edges: Array[Control] = []
var _face_size: Vector2 = Vector2.ZERO
var _place: Transform2D = Transform2D.IDENTITY
var _fit: float = 1.0
var _parted: float = 0.0
var _tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: int in 2:
		var half: Control = Control.new()
		# A mask, not a clip: a clip box is screen-aligned and the half is rotated.
		half.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		half.mouse_filter = Control.MOUSE_FILTER_IGNORE
		half.draw.connect(_draw_mask.bind(half))
		var face: CardView = CARD_SCENE.instantiate()
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		half.add_child(face)
		var edge: Control = Control.new()
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		edge.draw.connect(_draw_edge.bind(edge, side))
		half.add_child(edge)
		add_child(half)
		_halves.append(half)
		_faces.append(face)
		_edges.append(edge)
	visible = false


## The room the card takes once torn, in card pixels: its face plus the gap between the
## halves. Callout.shout reserves this much room on the band.
func held_size() -> Vector2:
	var face: Vector2 = _faces[0].custom_minimum_size
	return Vector2(face.x + PART, face.y)


## The halves on screen, for tests.
func halves() -> Array[Control]:
	return _halves.duplicate()


## How far the halves have parted, from 0 (whole) to 1.
func parted() -> float:
	return _parted


## Shows `card` at `band_transform` (centred on its origin, rotated with the band) at scale
## `fit`, tears it, and fades it with the banner after `duration` seconds in total. Returns
## the duration.
func tear(card: CardInstance, band_transform: Transform2D, fit: float, duration: float) -> float:
	UiMotion.end(_tween)
	_face_size = _faces[0].custom_minimum_size
	_place = band_transform
	_fit = fit
	var half_width: float = _face_size.x / 2.0
	for side: int in 2:
		var face: CardView = _faces[side]
		face.bind(card)
		face.pivot_offset = Vector2.ZERO
		face.position = Vector2(-half_width * side, 0.0)
		var half: Control = _halves[side]
		half.size = Vector2(half_width, _face_size.y)
		half.pivot_offset = Vector2.ZERO
		half.scale = Vector2.ONE * fit
		half.rotation = band_transform.get_rotation()
		_edges[side].size = half.size
		_edges[side].queue_redraw()
		half.queue_redraw()
	modulate.a = 1.0
	visible = true
	_tween = create_tween()
	if UiMotion.reduced():
		_part(1.0)
		_tween.tween_interval(duration)
		_tween.tween_callback(hide)
		return duration
	_part(0.0)
	Audio.fill(AudioEvents.MOTION_WIPE)
	var hold_time: float = minf(SHOW_TIME, maxf(0.0, duration - Callout.WHIP_OUT - TEAR_TIME))
	_tween.tween_interval(hold_time)
	var part_tween: MethodTweener = _tween.tween_method(_part, 0.0, 1.0, TEAR_TIME)
	part_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(maxf(0.0, duration - hold_time - TEAR_TIME - Callout.WHIP_OUT))
	_tween.tween_property(self, "modulate:a", 0.0, Callout.WHIP_OUT)
	_tween.tween_callback(hide)
	return duration


## Positions the halves parted by `amount` (0 to 1) of PART along the band.
func _part(amount: float) -> void:
	_parted = amount
	var half_width: float = _face_size.x / 2.0
	var gap: float = PART * amount
	var to_local: Transform2D = get_global_transform().affine_inverse()
	for side: int in 2:
		var left: float = -(_face_size.x + gap) / 2.0 + side * (half_width + gap)
		var corner: Vector2 = Vector2(left, -_face_size.y / 2.0) * _fit
		_halves[side].position = to_local * (_place * corner)


## Draws a half's mask: its own box, so the face shows only there even when rotated.
func _draw_mask(half: Control) -> void:
	half.draw_rect(Rect2(Vector2.ZERO, half.size), Color.WHITE)


## Draws the ragged torn edge along a half's inner side.
func _draw_edge(edge: Control, side: int) -> void:
	var wear_amount: float = BowlGrime.wear()
	var x: float = edge.size.x if side == 0 else 0.0
	var points: PackedVector2Array = [Vector2(x, 0.0)]
	for tooth: int in TEETH:
		var y: float = edge.size.y * (tooth + 0.5) / TEETH
		var bite: float = TOOTH if tooth % 2 == 0 else -TOOTH * 0.4
		points.append(Vector2(x - bite if side == 0 else x + bite, y))
	points.append(Vector2(x, edge.size.y))
	edge.draw_polyline(points, CampaignPaper.paper(wear_amount), 5.0)
	edge.draw_polyline(points, Color(BowlGrime.TEA, 0.3 + 0.4 * wear_amount), 1.5)
