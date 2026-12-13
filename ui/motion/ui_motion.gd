class_name UiMotion
extends RefCounted
## Shared interface motion: hover lift, staggered entrances, rolling numbers and stamps. It
## uses scale and fade, never position, so containers keep their layout. Each helper keeps
## its tween in node metadata, so a second call replaces the first. Reduced motion shortens
## or skips everything; the sounds still play.

## Durations of each motion and the reduced-motion scale.
const PRESETS: MotionPresets = preload("res://data/ui/motion_presets.tres")
## Setting key for reduced motion.
const SETTING: String = "reduced_motion"
## Scale a piece starts its entrance at.
const ENTER_SCALE: float = 0.96
## Metadata key holding a control's hover tween.
const TWEEN_META: StringName = &"ui_motion_tween"
## Metadata key holding a control's entrance tween.
const ENTER_META: StringName = &"ui_motion_enter"
## Metadata key holding a label's number-roll tween.
const COUNT_META: StringName = &"ui_motion_count"
## Metadata key holding a control's stamp tween.
const STAMP_META: StringName = &"ui_motion_stamp"
## Metadata key holding a control's pulse tween.
const PULSE_META: StringName = &"ui_motion_pulse"
## Metadata flag for a control that lifts on hover; its entrance then only fades, because
## its scale belongs to the hover.
const LIFTS: StringName = &"ui_motion_lifts"
## Metadata key holding the scale a lifting control grows to.
const LIFT_SCALE: StringName = &"ui_motion_lift_scale"
## Metadata flag for a control whose pivot follows its size.
const CENTRED: StringName = &"ui_motion_centred"
## Metadata key holding a rolling label's minimum width from before the first roll.
const WIDTH_META: StringName = &"ui_motion_width"
## Digits a rolling label measures, so it reserves the width of its widest one.
const DIGITS: String = "0123456789"


## True when the reduced-motion setting is on.
static func reduced() -> bool:
	return bool(Settings.value(SETTING))


## `base` duration in seconds, scaled down when motion is reduced.
static func seconds(base: float) -> float:
	return base * (PRESETS.reduced_scale if reduced() else 1.0)


## Kills `tween` if it is still running.
static func end(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()


## Kills the tween stored on `node` under `key`, stores `tween` there instead, and returns it.
static func hold(node: Node, key: StringName, tween: Tween) -> Tween:
	if node.has_meta(key):
		var running: Tween = node.get_meta(key)
		end(running)
	node.set_meta(key, tween)
	return tween


## Lifts a control on hover or focus and sinks it while pressed.
static func hoverable(control: Control) -> void:
	control.set_meta(LIFTS, true)
	control.set_meta(LIFT_SCALE, PRESETS.hover_scale)
	_center_pivot(control)
	control.mouse_entered.connect(_scale_to.bind(control, PRESETS.hover_scale))
	control.mouse_entered.connect(Audio.fill.bind(AudioEvents.MOTION_HOVER))
	control.mouse_exited.connect(_scale_to.bind(control, 1.0))
	control.focus_entered.connect(_scale_to.bind(control, PRESETS.hover_scale))
	control.focus_exited.connect(_scale_to.bind(control, 1.0))
	var button: BaseButton = control as BaseButton
	if button != null:
		button.button_down.connect(_scale_to.bind(control, PRESETS.press_scale))
		button.button_up.connect(_scale_to.bind(control, PRESETS.hover_scale))


## Global rectangle of `control` as scaled up by hover or focus about its pivot. Falls back
## to its normal global rectangle when it does not lift or motion is reduced.
static func lifted(control: Control) -> Rect2:
	var parent_control: Control = control.get_parent_control()
	if reduced() or parent_control == null or not control.has_meta(LIFT_SCALE):
		return control.get_global_rect()
	var rest: Rect2 = parent_control.get_global_transform() * Rect2(control.position, control.size)
	var pivot: Vector2 = control.pivot_offset + control.size * control.pivot_offset_ratio
	pivot = rest.position + pivot * rest.size / control.size
	var lift_scale: float = control.get_meta(LIFT_SCALE)
	return Rect2(pivot + (rest.position - pivot) * lift_scale, rest.size * lift_scale)


## Fades and settles `controls` in one after another, with the last in by enter_within
## however many there are. Buttons accept presses while still arriving.
static func enter(controls: Array[Control]) -> void:
	Audio.fill(AudioEvents.MOTION_ENTER)
	var stagger: float = PRESETS.enter_stagger
	if controls.size() > 1:
		var room: float = PRESETS.enter_within - PRESETS.enter_time
		stagger = minf(stagger, room / (controls.size() - 1))
	for index: int in controls.size():
		enter_at(controls[index], index * stagger)


## Brings `control` in after `delay` seconds. A `quiet` piece, or a control that lifts on
## hover, only fades.
static func enter_at(control: Control, delay: float, quiet: bool = false) -> void:
	if reduced():
		return
	control.modulate.a = 0.0
	var tween: Tween = hold(control, ENTER_META, control.create_tween().set_parallel(true))
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "modulate:a", 1.0, PRESETS.enter_time).set_delay(delay)
	if quiet or control.has_meta(LIFTS):
		return
	_center_pivot(control)
	control.scale = Vector2.ONE * ENTER_SCALE
	tween.tween_property(control, "scale", Vector2.ONE, PRESETS.enter_time).set_delay(delay)


## Scales a full-screen picture down to its size about its centre.
static func settle(picture: Control) -> void:
	Audio.fill(AudioEvents.MOTION_SETTLE)
	if reduced():
		return
	_center_pivot(picture)
	picture.scale = Vector2.ONE * PRESETS.settle_from
	var tween: Tween = picture.create_tween()
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(picture, "scale", Vector2.ONE, PRESETS.settle_time)


## Rolls a label's number from `from_value` to `to_value`, formatting each step with `format`.
## Returns the tween, or null when the number is set at once. The label reserves the width
## of its widest digits during and after the roll, so the font's non-tabular figures do not
## shift neighbouring controls.
static func count(label: Label, from_value: float, to_value: float, format: Callable) -> Tween:
	var end_text: String = format.call(to_value)
	var end_texts: Array[String] = [end_text]
	# A roll still running would overwrite the number set below.
	if label.has_meta(COUNT_META):
		var rolling: Tween = label.get_meta(COUNT_META)
		end(rolling)
	if reduced() or is_equal_approx(from_value, to_value):
		label.text = end_text
		_reserve(label, end_texts)
		return null
	Audio.fill(AudioEvents.MOTION_COUNT)
	var both_texts: Array[String] = [format.call(from_value), end_text]
	_reserve(label, both_texts)
	var tween: Tween = hold(label, COUNT_META, label.create_tween())
	tween.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_method(
		func(value: float) -> void: label.text = format.call(value),
		from_value,
		to_value,
		PRESETS.count_time
	)
	tween.tween_callback(_reserve.bind(label, end_texts))
	return tween


## Width of `text` in `label`'s font with every digit as wide as the widest digit.
static func widest(label: Label, text: String) -> float:
	var font: Font = label.get_theme_font("font")
	var px: int = label.get_theme_font_size("font_size")
	var widest_digit: String = DIGITS[0]
	var widest_width: float = 0.0
	for digit: String in DIGITS:
		var digit_width: float = font.get_string_size(digit, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if digit_width > widest_width:
			widest_width = digit_width
			widest_digit = digit
	var padded: String = text
	for digit: String in DIGITS:
		padded = padded.replace(digit, widest_digit)
	return ceilf(font.get_string_size(padded, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)


## Widens a rolling label to fit the widest of `texts`, never below its original minimum width.
static func _reserve(label: Label, texts: Array[String]) -> void:
	if not label.has_meta(WIDTH_META):
		label.set_meta(WIDTH_META, label.custom_minimum_size.x)
	var room: float = label.get_meta(WIDTH_META)
	for text: String in texts:
		room = maxf(room, widest(label, text))
	label.custom_minimum_size.x = room


## Scales and rotates `control` into place from large and tilted, like a stamp.
static func stamp(control: Control) -> Tween:
	Audio.fill(AudioEvents.MOTION_STAMP)
	_center_pivot(control)
	if reduced():
		return null
	control.scale = Vector2.ONE * PRESETS.stamp_from_scale
	control.rotation = PRESETS.stamp_tilt
	control.modulate.a = 0.0
	var tween: Tween = hold(control, STAMP_META, control.create_tween().set_parallel(true))
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "scale", Vector2.ONE, PRESETS.stamp_time)
	tween.tween_property(control, "rotation", 0.0, PRESETS.stamp_time)
	tween.tween_property(control, "modulate:a", 1.0, PRESETS.stamp_time * 0.5)
	return tween


## Briefly enlarges `control` to draw attention to a change.
static func pulse(control: Control) -> void:
	Audio.fill(AudioEvents.MOTION_PULSE)
	_center_pivot(control)
	if reduced():
		return
	var tween: Tween = hold(control, PULSE_META, control.create_tween())
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "scale", Vector2.ONE * 1.12, PRESETS.hover_time)
	tween.tween_property(control, "scale", Vector2.ONE, PRESETS.hover_time * 2.0)


static func _scale_to(control: Control, target: float) -> void:
	if reduced():
		control.scale = Vector2.ONE
		return
	var tween: Tween = hold(control, TWEEN_META, control.create_tween())
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "scale", Vector2.ONE * target, PRESETS.hover_time)


## Centres `control`'s pivot and keeps it centred on resize; a control in a Container has no
## size until the Container lays it out, after the entrance is requested.
static func _center_pivot(control: Control) -> void:
	control.pivot_offset = control.size / 2.0
	if control.has_meta(CENTRED):
		return
	control.set_meta(CENTRED, true)
	control.resized.connect(_center_pivot.bind(control))
