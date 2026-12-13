class_name ProseScroll
extends ScrollContainer
## Scrolling container for long prose, such as the ending's story and the cheat sheet. Up and
## down scroll it while focused, and it takes focus only when there is something to scroll.
## With a `cap` it is as tall as its content up to the cap; otherwise it fills its container.

## Pixels scrolled by one up or down press.
const STEP: int = 90
## Gap between the text and the scroll bar while the bar is shown, in pixels.
const BAR_GAP: int = 16

## Maximum height, or 0 to fill the container.
var cap: float = 0.0
var _content: Control = null
## Holds the content, with a right margin only while the scroll bar is shown.
var _gutter: MarginContainer = MarginContainer.new()


func _init(content: Control) -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus = true
	_content = content
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gutter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Lets content that fills the scroll's height, such as a centred column, keep doing so.
	_gutter.size_flags_vertical = content.size_flags_vertical
	_gutter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "top", "right", "bottom"]:
		_gutter.add_theme_constant_override("margin_" + side, 0)
	_gutter.add_child(content)
	add_child(_gutter)
	content.minimum_size_changed.connect(_fit)
	get_v_scroll_bar().changed.connect(_update_focus)


## Makes the scroll as tall as its content, up to `at_most`.
func fit_to(at_most: float) -> void:
	cap = at_most
	_fit()


func _fit() -> void:
	var content_height: float = _content.get_combined_minimum_size().y
	custom_minimum_size.y = 0.0 if cap <= 0.0 else minf(content_height, cap)


# Takes focus and adds the bar gap only while there is something to scroll.
func _update_focus() -> void:
	var bar: VScrollBar = get_v_scroll_bar()
	var scrolls: bool = bar.max_value > bar.page + 1.0
	focus_mode = Control.FOCUS_ALL if scrolls else Control.FOCUS_NONE
	_gutter.add_theme_constant_override("margin_right", BAR_GAP if scrolls else 0)


## True while there is something to scroll, which is also when it takes focus; for tests.
func can_scroll() -> bool:
	return focus_mode == Control.FOCUS_ALL


func _gui_input(event: InputEvent) -> void:
	var bar: VScrollBar = get_v_scroll_bar()
	var bottom: float = bar.max_value - bar.page
	if event.is_action_pressed("ui_down") and scroll_vertical < bottom - 1.0:
		scroll_vertical += STEP
		accept_event()
	elif event.is_action_pressed("ui_up") and scroll_vertical > 0:
		scroll_vertical -= STEP
		accept_event()
