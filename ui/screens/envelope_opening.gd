class_name EnvelopeOpening
extends RefCounted
## Opening animation of an envelope: it moves from its offer to the centre, opens, and its
## papers slide out into a row. A click or accept ends it at once and EnvelopeOverlay lays
## out the result. Papers not kept fall away at the end (`fall()`).

## Size of the envelope once it reaches the centre.
const FIGURE: Vector2 = Vector2(540, 340)
## Seconds the envelope takes to move to the centre.
const ARRIVE_TIME: float = 0.3
## Seconds the envelope takes to open.
const OPEN_TIME: float = 0.5
## Seconds each paper takes to slide to its place in the row.
const FAN_TIME: float = 0.32
## Seconds between one paper starting to slide and the next.
const FAN_STAGGER: float = 0.07
## Seconds the envelope takes to fade once its papers are out.
const FIGURE_FADE: float = 0.22
## Seconds a paper not kept takes to fall.
const FALL_TIME: float = 0.38
## Scale at which a paper leaves the envelope; it grows to full size.
const FAN_FROM: float = 0.35
## How far a paper not kept falls, in pixels.
const FALL: float = 340.0
## How far a paper not kept turns as it falls, in radians.
const FALL_TURN: float = 0.3
## Offset of the open envelope above the screen centre, above the row of papers.
const RAISED: Vector2 = Vector2(0, -40)
## Extra rotation of each paper compared with the previous one, in radians.
const FAN_TURN: float = 0.12

## Tweens of the act that are still running.
var _tweens: Array[Tween] = []


## True for the input that ends the act: a left click, accept or cancel.
static func ends(event: InputEvent) -> bool:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null:
		return click.pressed and click.button_index == MOUSE_BUTTON_LEFT
	return event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")


## Makes `falling` papers drop one after another, rotating and fading.
static func fall(falling: Array[ChoicePaper]) -> void:
	Audio.fill(AudioEvents.MOTION_FLY)
	for index: int in falling.size():
		var paper: ChoicePaper = falling[index]
		paper.keep.disabled = true
		var tween: Tween = paper.create_tween().set_parallel(true)
		tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		var delay: float = index * FAN_STAGGER
		var turn: float = FALL_TURN * (1.0 if index % 2 == 0 else -1.0)
		var time: float = FALL_TIME
		tween.tween_property(paper, "position:y", FALL, time).set_delay(delay)
		tween.tween_property(paper, "rotation", turn, time).set_delay(delay)
		tween.tween_property(paper, "modulate:a", 0.0, time).set_delay(delay)


## Plays the act on `overlay`, starting at the screen rect `offer_rect`, then calls `done`.
func play(
	overlay: Control,
	dim: Control,
	figure: EnvelopeFigure,
	column: Control,
	papers: Array[ChoicePaper],
	offer_rect: Rect2,
	done: Callable
) -> void:
	dim.modulate.a = 0.0
	column.modulate.a = 0.0
	figure.visible = true
	figure.position = offer_rect.position - overlay.global_position
	figure.size = offer_rect.size
	# The page may not be laid out yet, so aim at the viewport centre.
	var screen_centre: Vector2 = overlay.get_viewport_rect().size / 2.0 - overlay.global_position
	var target: Vector2 = screen_centre - FIGURE / 2.0 + RAISED
	var fan_total: float = FAN_TIME + FAN_STAGGER * papers.size()
	var tween: Tween = overlay.create_tween()
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(dim, "modulate:a", 1.0, ARRIVE_TIME)
	tween.parallel().tween_property(figure, "position", target, ARRIVE_TIME)
	tween.parallel().tween_property(figure, "size", FIGURE, ARRIVE_TIME)
	var open_tweener: PropertyTweener = tween.tween_property(figure, "opened", 1.0, OPEN_TIME)
	open_tweener.set_trans(Tween.TRANS_SINE)
	tween.tween_callback(_fan.bind(figure, column, papers))
	tween.tween_interval(fan_total)
	tween.tween_property(figure, "modulate:a", 0.0, FIGURE_FADE)
	tween.tween_callback(_end.bind(done))
	_tweens.append(tween)


## True while any tween of the act is running.
func is_playing() -> bool:
	return not _tweens.is_empty()


## Stops the act where it is; the caller lays the pieces out.
func stop() -> void:
	for tween: Tween in _tweens:
		if tween.is_valid():
			tween.kill()
	_tweens.clear()


func _fan(figure: EnvelopeFigure, column: Control, papers: Array[ChoicePaper]) -> void:
	Audio.fill(AudioEvents.MOTION_ENTER)
	var mouth: Vector2 = figure.global_position + figure.size / 2.0
	var heading: Tween = column.create_tween()
	heading.tween_property(column, "modulate:a", 1.0, FAN_TIME)
	_tweens.append(heading)
	for index: int in papers.size():
		var paper: ChoicePaper = papers[index]
		var place: Control = paper.get_parent() as Control
		paper.position = mouth - place.global_position - paper.size / 2.0
		paper.scale = Vector2.ONE * FAN_FROM
		paper.rotation = (index - (papers.size() - 1) / 2.0) * FAN_TURN
		var tween: Tween = paper.create_tween().set_parallel(true)
		tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		var delay: float = index * FAN_STAGGER
		var seconds: float = FAN_TIME
		tween.tween_property(paper, "position", Vector2.ZERO, seconds).set_delay(delay)
		tween.tween_property(paper, "scale", Vector2.ONE, seconds).set_delay(delay)
		tween.tween_property(paper, "rotation", 0.0, seconds).set_delay(delay)
		_tweens.append(tween)


func _end(done: Callable) -> void:
	_tweens.clear()
	done.call()
