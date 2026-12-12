class_name TableFx
extends Control
## Numbers in flight over the table: a play's points leaving the tally for the ledger, and
## the small tags of what each thing that fired added to a play's score, beside it. Labels
## are made once and reused in turn. Nothing here takes the mouse. A flight carries nothing
## the table doesn't show at rest, so reduced motion drops it; a tag still shows under
## reduced motion, standing still, since it says what the tally's figures only show the sum
## of.

## How many flying figures are made, so that many can be in flight at once.
const FLIERS: int = 6
## A flying figure's type at Standard.
const FLY_SIZE: int = 38
## Seconds a figure takes to fly from the tally to the ledger.
const FLY_TIME: float = 0.5
## A flying figure's scale as it leaves (x) and as it lands (y).
const FLY_SCALE: Vector2 = Vector2(1.3, 0.7)
## How many tags are made, so that many can show at once.
const TAGS: int = 6
## A tag's type at Standard.
const TAG_SIZE: int = 22
## A tag stands this far above what it labels, and never higher than the bar's foot.
const TAG_GAP: float = 4.0
## The least y a tag may stand at, the bar's foot, in pixels; below it, a tag goes under what it
## labels.
const TAG_TOP: float = 82.0

var _fliers: Array[Label] = []
var _next_flier: int = 0
var _tags: Array[Label] = []
var _next_tag: int = 0
## Each label's flight or tag under way, so the label's next use replaces it.
var _tweens: Dictionary[Label, Tween] = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for _index: int in FLIERS:
		_fliers.append(_made(FLY_SIZE))
	for _index: int in TAGS:
		_tags.append(_made(TAG_SIZE))


## Shows a short tag, such as "+30 Grain", just above a box on screen, or below it when
## there is no room above. It rises a little as it fades, or under reduced motion stands
## still until it goes. Returns the tag, for tests.
func tag(text: String, around: Rect2, color: Color) -> Label:
	var label: Label = _tags[_next_tag]
	_next_tag = (_next_tag + 1) % TAGS
	_show(label, text, color, TAG_SIZE)
	# Centred by its ink, which a sign or a figure's bearing sets off its box's middle.
	var ink: Rect2 = TypeInk.of_label(label)
	var at: Vector2 = Vector2(
		around.get_center().x - ink.get_center().x, around.position.y - TAG_GAP - label.size.y
	)
	if at.y < TAG_TOP:
		at.y = around.end.y + TAG_GAP
	at.x = clampf(at.x, TAG_GAP, maxf(TAG_GAP, size.x - label.size.x - TAG_GAP))
	label.position = at - global_position
	var hold: float = UiMotion.PRESETS.score_label_time
	var tween: Tween = label.create_tween()
	_tweens[label] = tween
	if UiMotion.reduced():
		tween.tween_interval(hold)
	else:
		tween.set_parallel(true)
		tween.tween_property(
			label, "position:y", label.position.y - UiMotion.PRESETS.score_label_rise, hold
		)
		tween.tween_property(label, "modulate:a", 0.0, hold * 0.4).set_delay(hold * 0.6)
		tween.chain()
	tween.tween_callback(label.hide)
	return label


## The tags showing now, for tests.
func shown_tags() -> Array[Label]:
	var shown: Array[Label] = []
	for label: Label in _tags:
		if label.visible:
			shown.append(label)
	return shown


## Sends text from one point on screen to another, shrinking as it lands. Reduced
## motion skips it: the ledger shows the same number.
func fly(text: String, from: Vector2, to: Vector2, color: Color) -> void:
	if UiMotion.reduced():
		return
	var label: Label = _flier(text, color)
	_launch(label, from - label.pivot_offset, to)


## Sends text off a ticket to a point on screen: it leaves centred on the ticket by its ink
## and TAG_GAP clear above the ticket's top, as a step's tag stands, so it never stands on
## the ticket's own figure, and rises from there (fix 19: the total's figure started on its
## ticket's middle, over the figure it repeats). Reduced motion skips it.
func fly_off(text: String, ticket: Rect2, to: Vector2, color: Color) -> void:
	if UiMotion.reduced():
		return
	var label: Label = _flier(text, color)
	var ink: Rect2 = TypeInk.of_label(label)
	# The label is scaled about its pivot, so its ink's place from the pivot scales too.
	var middle: float = (ink.get_center().x - label.pivot_offset.x) * FLY_SCALE.x
	var foot: float = (ink.end.y - label.pivot_offset.y) * FLY_SCALE.x
	var pivot: Vector2 = Vector2(ticket.get_center().x - middle, ticket.position.y - TAG_GAP - foot)
	_launch(label, pivot - label.pivot_offset, to)


## The next flying figure, showing text in color at its leaving scale.
func _flier(text: String, color: Color) -> Label:
	Audio.fill(AudioEvents.MOTION_FLY)
	var label: Label = _fliers[_next_flier]
	_next_flier = (_next_flier + 1) % FLIERS
	_show(label, text, color, FLY_SIZE)
	label.scale = Vector2.ONE * FLY_SCALE.x
	return label


## Flies label from start, its box's corner on screen, to centre on to, shrinking as it lands.
func _launch(label: Label, start: Vector2, to: Vector2) -> void:
	label.position = start - global_position
	var tween: Tween = label.create_tween().set_parallel(true)
	_tweens[label] = tween
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(label, "position", to - global_position - label.pivot_offset, FLY_TIME)
	tween.tween_property(label, "scale", Vector2.ONE * FLY_SCALE.y, FLY_TIME)
	tween.chain().tween_callback(label.hide)


func _show(label: Label, text: String, color: Color, font_size: int) -> void:
	UiMotion.end(_tweens.get(label))
	label.text = text
	label.add_theme_font_size_override("font_size", TextSize.px(font_size))
	label.add_theme_color_override("font_color", color)
	label.reset_size()
	label.pivot_offset = label.size / 2.0
	label.scale = Vector2.ONE
	label.rotation = 0.0
	label.modulate.a = 1.0
	label.visible = true
	move_child(label, -1)


func _made(font_size: int) -> Label:
	var label: Label = Label.new()
	label.theme_type_variation = CommonsTheme.TITLE
	label.add_theme_font_size_override("font_size", TextSize.px(font_size))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ScreenKit.paper_outline(label)
	label.visible = false
	add_child(label)
	return label
