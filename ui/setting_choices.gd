class_name SettingChoices
extends HBoxContainer
## Settings-sheet row that picks one setting from a few check boxes after its name label.
## The boxes form one button group, wrap when the row is too narrow, and follow the setting
## when something else changes it.

var _key: String
var _boxes: Dictionary[int, CheckBox] = {}
var _enabled_when: Callable


## `choices` maps each setting value to its text, in display order. `box_name` has one %d
## for the value and names each box. While `enabled_when` is given and returns false, the
## boxes are disabled.
func _init(
	key: String,
	label: Label,
	choices: Dictionary[int, String],
	box_name: String,
	enabled_when: Callable = Callable()
) -> void:
	_key = key
	_enabled_when = enabled_when
	add_theme_constant_override("separation", ScreenKit.STYLE.gap)
	add_child(label)
	var flow: HFlowContainer = HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", ScreenKit.STYLE.gap)
	add_child(flow)
	var group: ButtonGroup = ButtonGroup.new()
	for value: int in choices:
		var choice: CheckBox = CheckBox.new()
		choice.name = box_name % value
		choice.button_group = group
		choice.text = choices[value]
		choice.toggled.connect(_on_toggled.bind(value))
		flow.add_child(choice)
		_boxes[value] = choice
	_show()


func _enter_tree() -> void:
	Settings.changed.connect(_on_setting)


func _exit_tree() -> void:
	Settings.changed.disconnect(_on_setting)


## The box for `value`, or null if it is not offered.
func box(value: int) -> CheckBox:
	return _boxes.get(value, null)


func _on_toggled(on: bool, value: int) -> void:
	if on and value != int(Settings.value(_key)):
		Settings.set_value(_key, value)


func _on_setting(_changed: String) -> void:
	_show()


## Ticks the box of the current value without emitting, and disables the boxes while
## `enabled_when` is false.
func _show() -> void:
	var current_box: CheckBox = box(_held())
	var enabled: bool = not _enabled_when.is_valid() or bool(_enabled_when.call())
	for value: int in _boxes:
		_boxes[value].set_pressed_no_signal(_boxes[value] == current_box)
		_boxes[value].disabled = not enabled


## The value whose box is ticked: the setting's value, or if it has no box (a damaged file
## or an oversized window), the nearest offered value below it.
func _held() -> int:
	var chosen: int = int(Settings.value(_key))
	var held: int = int(_boxes.keys().min())
	for value: int in _boxes:
		if value <= chosen:
			held = maxi(held, value)
	return held
