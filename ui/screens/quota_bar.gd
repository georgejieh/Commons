class_name QuotaBar
extends ProgressBar
## Bar showing Quota progress with the count written on it. It fills as work points arrive,
## turns gold and gets a "met" seal once the Quota is met, and gets a black seal if the Quota
## ends short. Its figures follow ShownFigures: as they are, without the target (no fill or
## seal), or as fulfilled.

## Emitted when `fill_to` has shown its value, immediately with reduced motion.
signal filled

## How the bar shows its figures: as they are, without the target, or as fulfilled.
enum Shown { AS_IS, NO_TARGET, FULFILLED }

## Seal shown on the bar once the Quota is met.
var seal: InkSeal = InkSeal.new()
var _text: Label = Label.new()
var _fill: StyleBoxFlat = StyleBoxFlat.new()
var _target: float = 1.0
var _shown: float = 0.0
var _tween: Tween = null
var _mode: Shown = Shown.AS_IS


func _init() -> void:
	show_percentage = false
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ground: StyleBoxFlat = StyleBoxFlat.new()
	ground.bg_color = ScreenKit.BAR_GROUND
	add_theme_stylebox_override("background", ground)
	_fill.bg_color = ScreenKit.GRAIN_BAR
	add_theme_stylebox_override("fill", _fill)
	_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	_text.add_theme_color_override("font_color", ScreenKit.PAPER)
	_text.add_theme_color_override("font_outline_color", ScreenKit.INK)
	_text.add_theme_constant_override("outline_size", 6)
	add_child(_text)
	add_child(seal)


## Sizes the bar, its count text and its seal, which overhangs the bar's right end.
func setup(bar_size: Vector2, seal_width: float, font_size: int) -> void:
	_text.add_theme_font_size_override("font_size", TextSize.px(font_size))
	# The bar is at least as tall as its count so larger text does not overflow the paper.
	var bar_height: float = maxf(bar_size.y, ceilf(_text.get_combined_minimum_size().y))
	custom_minimum_size = Vector2(bar_size.x, bar_height)
	seal.prepare(tr("table.quota_met"), ScreenKit.RED, seal_width)
	seal.position = Vector2(bar_size.x - seal_width * 0.6, (bar_height - seal_width) / 2.0)
	show_value(_shown)


## Sets the Quota the bar fills toward (at least 1) and redraws the count and seal.
func set_target(target: float) -> void:
	_target = maxf(target, 1.0)
	show_value(_shown)


## Sets how the bar shows its figures.
func show_as(mode: Shown) -> void:
	if mode != _mode:
		_mode = mode
		show_value(_shown)


## The display mode for `state`, as decided by ShownFigures.
static func mode_for(state: RunView) -> Shown:
	if ShownFigures.all_success():
		return Shown.FULFILLED
	return Shown.AS_IS if ShownFigures.shows_target(state) else Shown.NO_TARGET


## Shows `amount` immediately: the fill, the count, and the seal once it reaches the target.
func show_value(amount: float) -> void:
	_shown = amount
	var met: bool = amount >= _target
	max_value = _target
	value = minf(amount, _target)
	_fill.bg_color = ScreenKit.GLOW if met else ScreenKit.GRAIN_BAR
	_text.text = tr("table.quota").format(
		{"progress": Strings.score(amount), "target": Strings.score(_target)}
	)
	if _mode == Shown.NO_TARGET:
		value = 0.0
		_text.text = tr(ShownFigures.QUOTA_DARK).format({"progress": Strings.score(amount)})
		seal.visible = false
		return
	if _mode == Shown.FULFILLED:
		met = true
		value = _target
		_fill.bg_color = ScreenKit.GLOW
		_text.text = tr(ShownFigures.FULFILLED)
	if met and not seal.visible:
		seal.prepare(tr("table.quota_met"), ScreenKit.RED, seal.size.x)
		seal.press()
	elif not met:
		seal.visible = false


## Animates from the shown value to `target_value` over `seconds` after `delay`, then emits
## `filled`. With reduced motion it shows the value at once.
func fill_to(target_value: float, seconds: float, delay: float = 0.0) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if UiMotion.reduced() or seconds <= 0.0:
		show_value(target_value)
		filled.emit()
		return
	_tween = create_tween()
	_tween.tween_interval(delay)
	_tween.tween_callback(Audio.fill.bind(AudioEvents.MOTION_COUNT))
	var fill_tweener: MethodTweener = _tween.tween_method(show_value, _shown, target_value, seconds)
	fill_tweener.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(filled.emit)


## Puts a black seal on a Quota that ended short, unless the bar shows it as fulfilled.
func seal_short() -> void:
	if _mode == Shown.FULFILLED:
		return
	seal.prepare(tr("summary.short"), ScreenKit.INK, seal.size.x)
	seal.press()


## True once the shown value has reached the target.
func is_met() -> bool:
	return _shown >= _target


## The text written on the bar, for tests.
func text() -> String:
	return _text.text


## The seal's text, or "" while it is hidden, for tests.
func seal_word() -> String:
	return seal.word() if seal.visible else ""
