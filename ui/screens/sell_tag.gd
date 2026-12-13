class_name SellTag
extends Control
## Sell button over the bottom of a held Cadre's or Campaign's paper in a shop. It shows
## while the paper is hovered or focused. Selling takes two presses: the first asks
## "Sell for N?", the second sells. Leaving the paper cancels the question.
## If the item cannot be sold, the button is disabled and shows the reason.

## The button was pressed a second time: sell.
signal confirmed
## The paper gained or lost focus; the screen uses it to show its slip.
signal focus_changed(focused: bool)

## Button font size at the standard text size.
const FONT: int = 16
## Button height in pixels.
const HEIGHT: float = 34.0
## Button width in pixels.
const WIDTH: float = 84.0
## Distance in pixels from the paper's bottom edge to the button.
const LIFT: float = 2.0

## The button; tests read its text.
var button: Button = ScreenKit.button("", CommonsTheme.GHOST)

var _host: Control
var _price: int = 0
var _why: String = ""
## The held item the tag is for; a pending question is cancelled when the item changes.
var _item: String = ""
var _asking: bool = false
var _hovered: bool = false
var _focused: bool = false
var _offered: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(WIDTH, HEIGHT)
	button.add_theme_font_size_override("font_size", TextSize.px(FONT))
	BuyTicket.readable(button)
	button.pressed.connect(press)
	add_child(button)
	visible = false


## Adds a tag at the bottom of `host` that follows its hover and focus.
static func attach(host: Control) -> SellTag:
	var tag: SellTag = SellTag.new()
	tag._host = host
	host.add_child(tag)
	tag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tag.button.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE
	)
	tag.button.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tag.button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tag.button.offset_bottom = -LIFT
	host.mouse_entered.connect(tag._on_hover.bind(true))
	host.mouse_exited.connect(tag._on_hover.bind(false))
	host.focus_entered.connect(tag._on_focus.bind(true))
	host.focus_exited.connect(tag._on_focus.bind(false))
	host.gui_input.connect(tag._on_host_input)
	return tag


## Offers `item` for `price`, or shows `reason` (disabled) if it cannot be sold now.
## A pending question about a different item or price is cancelled.
func offer(price: int, reason: String = "", item: String = "") -> void:
	if item != _item or price != _price or reason != _why:
		_asking = false
	_item = item
	_offered = true
	_price = price
	_why = reason
	_host.focus_mode = Control.FOCUS_ALL
	_show()


## Marks the paper as holding nothing to sell.
func withdraw() -> void:
	_offered = false
	_asking = false
	_item = ""
	_host.focus_mode = Control.FOCUS_NONE
	_show()


## True while the button waits for a confirming press, for tests.
func is_asking() -> bool:
	return _asking


## Handles a press: the first asks, the second emits `confirmed`.
func press() -> void:
	if not _offered or not _why.is_empty() or not visible:
		return
	if _asking:
		_asking = false
		_show()
		confirmed.emit()
		return
	_asking = true
	_show()
	UiMotion.pulse(button)


func _on_hover(on: bool) -> void:
	_hovered = on
	if not on and not _focused:
		_asking = false
	_show()


func _on_focus(on: bool) -> void:
	_focused = on
	if not on and not _hovered:
		_asking = false
	_show()
	focus_changed.emit(on)


func _on_host_input(event: InputEvent) -> void:
	if _focused and event.is_action_pressed("ui_accept"):
		_host.accept_event()
		press()


func _show() -> void:
	visible = _offered and (_hovered or _focused)
	button.disabled = not _why.is_empty()
	if not _why.is_empty():
		button.text = _why
	elif _asking:
		button.text = tr("store.sell.confirm").format({"price": _price})
	else:
		button.text = tr("store.sell").format({"price": _price})
