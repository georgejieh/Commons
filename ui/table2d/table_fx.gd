class_name TableFx
extends Control
## Floating numbers over the table: a play's points flying from the tally to the ledger, and
## tags showing what each fired effect added to the score. Labels are created once and
## reused in turn, and ignore the mouse. Reduced motion drops the flights but keeps the tags,
## which stay still.

## Number of flying-figure labels, which is how many can be in flight at once.
const FLIERS: int = 6
## Font size of a flying figure at Standard text size.
const FLY_SIZE: int = 38
## Seconds a figure takes to fly from the tally to the ledger.
const FLY_TIME: float = 0.5
## Scale of a flying figure when it leaves (x) and when it lands (y).
const FLY_SCALE: Vector2 = Vector2(1.3, 0.7)
## Number of tag labels, which is how many can show at once.
const TAGS: int = 6
## Font size of a tag at Standard text size.
const TAG_SIZE: int = 22
## Gap in pixels between a tag and the box it labels (above it, but not above TAG_TOP).
const TAG_GAP: float = 4.0
## Smallest y a tag may have, at the bottom of the top bar; a tag that would go higher is
## placed below the box it labels instead.
const TAG_TOP: float = 82.0

var _fliers: Array[Label] = []
var _next_flier: int = 0
var _tags: Array[Label] = []
var _next_tag: int = 0
## Each label's active tween, so reusing the label replaces it.
var _tweens: Dictionary[Label, Tween] = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for _index: int in FLIERS:
		_fliers.append(_made(FLY_SIZE))
	for _index: int in TAGS:
		_tags.append(_made(TAG_SIZE))


## Shows a short tag, such as "+30 Grain", above the screen rect `target`, or below it if
## there is no room above. It rises and fades, or under reduced motion stays still until it
## ends. Returns the tag label.
func tag(text: String, target: Rect2, color: Color) -> Label:
	var label: Label = _tags[_next_tag]
	_next_tag = (_next_tag + 1) % TAGS
	_show(label, text, color, TAG_SIZE)
	# Centre by ink, since a sign or digit's bearing offsets the text from its box's middle.
	var ink: Rect2 = TypeInk.of_label(label)
	var tag_pos: Vector2 = Vector2(
		target.get_center().x - ink.get_center().x, target.position.y - TAG_GAP - label.size.y
	)
	if tag_pos.y < TAG_TOP:
		tag_pos.y = target.end.y + TAG_GAP
	tag_pos.x = clampf(tag_pos.x, TAG_GAP, maxf(TAG_GAP, size.x - label.size.x - TAG_GAP))
	label.position = tag_pos - global_position
	var duration: float = UiMotion.PRESETS.score_label_time
	var tween: Tween = label.create_tween()
	_tweens[label] = tween
	if UiMotion.reduced():
		tween.tween_interval(duration)
	else:
		tween.set_parallel(true)
		tween.tween_property(
			label, "position:y", label.position.y - UiMotion.PRESETS.score_label_rise, duration
		)
		tween.tween_property(label, "modulate:a", 0.0, duration * 0.4).set_delay(duration * 0.6)
		tween.chain()
	tween.tween_callback(label.hide)
	return label


## Returns the tags currently visible. Used by tests.
func shown_tags() -> Array[Label]:
	var visible_tags: Array[Label] = []
	for label: Label in _tags:
		if label.visible:
			visible_tags.append(label)
	return visible_tags


## Flies `text` from one screen point to another, shrinking as it lands. Skipped under
## reduced motion, since the ledger shows the same number.
func fly(text: String, from: Vector2, to: Vector2, color: Color) -> void:
	if UiMotion.reduced():
		return
	var label: Label = _flier(text, color)
	_launch(label, from - label.pivot_offset, to)


## Flies `text` from above the `ticket` rect to a screen point. It starts centred on the
## ticket by its ink and TAG_GAP above the ticket's top, so it does not cover the ticket's own
## figure. Skipped under reduced motion.
func fly_off(text: String, ticket: Rect2, to: Vector2, color: Color) -> void:
	if UiMotion.reduced():
		return
	var label: Label = _flier(text, color)
	var ink: Rect2 = TypeInk.of_label(label)
	# The label scales about its pivot, so the ink's offset from the pivot scales too.
	var ink_middle: float = (ink.get_center().x - label.pivot_offset.x) * FLY_SCALE.x
	var ink_bottom: float = (ink.end.y - label.pivot_offset.y) * FLY_SCALE.x
	var pivot: Vector2 = Vector2(
		ticket.get_center().x - ink_middle, ticket.position.y - TAG_GAP - ink_bottom
	)
	_launch(label, pivot - label.pivot_offset, to)


## Returns the next flying-figure label, showing `text` in `color` at its starting scale.
func _flier(text: String, color: Color) -> Label:
	Audio.fill(AudioEvents.MOTION_FLY)
	var label: Label = _fliers[_next_flier]
	_next_flier = (_next_flier + 1) % FLIERS
	_show(label, text, color, FLY_SIZE)
	label.scale = Vector2.ONE * FLY_SCALE.x
	return label


## Flies `label` from `start` (its top left corner on screen) to centre on `to`, shrinking as
## it lands.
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
