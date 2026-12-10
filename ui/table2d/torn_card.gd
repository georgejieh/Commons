class_name TornCard
extends Control
## Plot Seized at the table (ADR 0023): the destroyed plot card is held up on the cut-in's
## band beside its words, as a villager's face is, tilted with the band and as tall as a
## face, and tears in two down a ragged line, its halves parting along the band by PART
## (fix 18: it stood upright out of the band's top and fell away off it). Both halves keep
## to the room the band gave them, so the card, its tear and the gap stay whole on the
## cloth, scaled and never cropped, and leave with the banner. Two copies of the real face
## masked to each half make the halves; the torn edge is old paper, worn with
## BowlGrime.wear(). Reduced motion shows the card already torn, still; quiet replays show
## nothing.

## The card view scene the two halves are made from.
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
		# A mask, not a clip: a clip is a box square to the screen, and the half is turned.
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


## The room the card takes once torn, in its own pixels: its face and the gap its halves
## part by. Callout.shout keeps this much room on the band.
func held_size() -> Vector2:
	var face: Vector2 = _faces[0].custom_minimum_size
	return Vector2(face.x + PART, face.y)


## The halves on screen, for tests.
func halves() -> Array[Control]:
	return _halves.duplicate()


## How far the halves have parted, from 0 (the card whole) to 1.
func parted() -> float:
	return _parted


## Holds card up at place, its middle at the origin and turned with the band, at the scale
## fit, tears it and keeps it there for the banner's seconds, lasts, then lets it go with
## the banner. Returns how long the beat lasts.
func tear(card: CardInstance, place: Transform2D, fit: float, lasts: float) -> float:
	UiMotion.end(_tween)
	_face_size = _faces[0].custom_minimum_size
	_place = place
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
		half.rotation = place.get_rotation()
		_edges[side].size = half.size
		_edges[side].queue_redraw()
		half.queue_redraw()
	modulate.a = 1.0
	visible = true
	_tween = create_tween()
	if UiMotion.reduced():
		_part(1.0)
		_tween.tween_interval(lasts)
		_tween.tween_callback(hide)
		return lasts
	_part(0.0)
	Audio.fill(AudioEvents.MOTION_WIPE)
	var hold: float = minf(SHOW_TIME, maxf(0.0, lasts - Callout.WHIP_OUT - TEAR_TIME))
	_tween.tween_interval(hold)
	var parting: MethodTweener = _tween.tween_method(_part, 0.0, 1.0, TEAR_TIME)
	parting.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(maxf(0.0, lasts - hold - TEAR_TIME - Callout.WHIP_OUT))
	_tween.tween_property(self, "modulate:a", 0.0, Callout.WHIP_OUT)
	_tween.tween_callback(hide)
	return lasts


## Stands the halves parted by a share of PART along the band, about its place.
func _part(share: float) -> void:
	_parted = share
	var half_width: float = _face_size.x / 2.0
	var gap: float = PART * share
	var to_local: Transform2D = get_global_transform().affine_inverse()
	for side: int in 2:
		var left: float = -(_face_size.x + gap) / 2.0 + side * (half_width + gap)
		var corner: Vector2 = Vector2(left, -_face_size.y / 2.0) * _fit
		_halves[side].position = to_local * (_place * corner)


## A half's mask: its own box, so its face shows only there however it is turned.
func _draw_mask(half: Control) -> void:
	half.draw_rect(Rect2(Vector2.ZERO, half.size), Color.WHITE)


## The ragged torn edge along each half's inner side, in worn paper.
func _draw_edge(edge: Control, side: int) -> void:
	var worn: float = BowlGrime.wear()
	var x: float = edge.size.x if side == 0 else 0.0
	var points: PackedVector2Array = [Vector2(x, 0.0)]
	for tooth: int in TEETH:
		var y: float = edge.size.y * (tooth + 0.5) / TEETH
		var bite: float = TOOTH if tooth % 2 == 0 else -TOOTH * 0.4
		points.append(Vector2(x - bite if side == 0 else x + bite, y))
	points.append(Vector2(x, edge.size.y))
	edge.draw_polyline(points, CampaignPaper.paper(worn), 5.0)
	edge.draw_polyline(points, Color(BowlGrime.TEA, 0.3 + 0.4 * worn), 1.5)
