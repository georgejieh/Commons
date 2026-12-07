class_name SkipConfirm
extends Control
## Asks once before the arrival is skipped (ADR 0026): "Skip the arrival?" on the arrival's
## torn scrap, with Stay and Skip on the desk's brass plates, one size. Stay has the focus
## and its glow, so a stray accept press keeps the player in, and Cancel stays too.

## Emitted when the player answers Skip.
signal skipped

## The scrim laid over the screen behind the question.
const DIM: Color = Color(0.05, 0.03, 0.02, 0.7)
## The type size of the question, at Standard.
const QUESTION_SIZE: int = 28
## The answers' words, which share one size of plate.
const ANSWERS: Array[String] = ["tutorial.skip.no", "tutorial.skip.yes"]
## Between the question and the answers, and between the two answers.
const GAP: int = 14

var _question: Label
var _stay: PropButton
var _skip: PropButton
var _before: Control = null


func _ready() -> void:
	# Offsets too: anchors alone keep the size a new control has, none.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim: ColorRect = ColorRect.new()
	dim.color = DIM
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var paper: PanelContainer = TutorialSlip.scrap()
	var sheet: VBoxContainer = VBoxContainer.new()
	sheet.add_theme_constant_override("separation", GAP)
	paper.add_child(sheet)
	_question = ScreenKit.label(tr("tutorial.skip.confirm"), QUESTION_SIZE, ScreenKit.INK)
	sheet.add_child(_question)
	var answers: HBoxContainer = HBoxContainer.new()
	answers.add_theme_constant_override("separation", GAP)
	answers.alignment = BoxContainer.ALIGNMENT_CENTER
	_stay = TutorialSlip.brass_plate(tr("tutorial.skip.no"), ANSWERS)
	_stay.pressed.connect(_answer.bind(false))
	_skip = TutorialSlip.brass_plate(tr("tutorial.skip.yes"), ANSWERS)
	_skip.pressed.connect(_answer.bind(true))
	for button: Button in [_stay, _skip]:
		answers.add_child(button)
	sheet.add_child(answers)
	center.add_child(paper)
	visible = false


## Asks, at the text size chosen now: the question outlives screens.
func ask() -> void:
	_question.add_theme_font_size_override("font_size", TextSize.px(QUESTION_SIZE))
	for button: PropButton in [_stay, _skip]:
		TutorialSlip.fit_plate(button, ANSWERS)
	_before = get_viewport().gui_get_focus_owner()
	visible = true
	move_to_front()
	_stay.grab_focus()


## True while the question shows; for tests.
func is_asking() -> bool:
	return visible


## The Stay button, for tests.
func stay_button() -> Button:
	return _stay


## The Skip button, for tests.
func skip_button() -> Button:
	return _skip


func _answer(skip: bool) -> void:
	visible = false
	if skip:
		skipped.emit()
		return
	if _before != null and is_instance_valid(_before) and _before.is_visible_in_tree():
		_before.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		_answer(false)
		get_viewport().set_input_as_handled()
