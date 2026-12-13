class_name NeedPanel
extends PanelContainer
## Sheet asking how much of the Commons to claim. The claim is a share of the pool, with a
## preview of the payout if the teammate claims a fair half. The pool is split in proportion
## to the two declared needs. A claim above the fair half is a lie, and an audit that catches
## it costs Denunciation.

## Emitted with the need the player declares when they press Declare.
signal declared(need: int)

## Sheet width in pixels; wide enough that the text wraps at most once at the standard size.
const WIDTH: float = 520.0
## Width of the Declare button, in pixels.
const DECLARE_WIDTH: float = 240.0
## Distance from the sheet's edge to its printed inner rule, in pixels.
const INNER_RULE: float = 17.0

## Centre of the panel; it resizes around this point.
var center: Vector2 = Vector2.ZERO
## Lowest y the panel's bottom may reach, when set; a taller sheet grows upward instead.
var foot: float = 0.0
## Highest y the panel's top may reach, when set.
var head: float = 0.0

## Label showing the claim as a percentage of the pool.
var shown: Label = Label.new()
## Button that raises the claim by one step.
var more: Button = ScreenKit.button("+", CommonsTheme.GHOST)
## Label describing the claim: honest, a lie and its risk, or less than needed.
var note: Label = Label.new()
var _need: int = 0
var _true_need: int = 0
var _cap: int = 0
var _lie_cost: int = 0
var _audit_percent: int = 0
var _pool_units: int = 0
var _mate: String = ""
var _pool: Label = Label.new()
var _rule: Label = Label.new()
var _less: Button = ScreenKit.button("−", CommonsTheme.GHOST)
var _preview: Label = Label.new()
var _declare: Button = ScreenKit.button("", CommonsTheme.PRIMARY)


func _ready() -> void:
	theme_type_variation = CommonsTheme.SHEET
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size = Vector2(WIDTH, 0)
	box.add_child(ScreenKit.styled(tr("need.title"), CommonsTheme.TITLE))
	shown.theme_type_variation = CommonsTheme.TITLE
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shown.custom_minimum_size = Vector2(120, 0)
	for button: Button in [_less, more]:
		button.custom_minimum_size = Vector2(64, 0)
		button.focus_mode = Control.FOCUS_NONE
	_less.pressed.connect(_step.bind(-1))
	more.pressed.connect(_step.bind(1))
	var stepper: HBoxContainer = HBoxContainer.new()
	stepper.alignment = BoxContainer.ALIGNMENT_CENTER
	for child: Control in [_less, shown, more]:
		stepper.add_child(child)
	_declare.text = tr("need.declare")
	_declare.custom_minimum_size = Vector2(DECLARE_WIDTH, 0)
	_declare.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_declare.pressed.connect(func() -> void: declared.emit(_need))
	for label: Label in [_pool, _rule, _preview, note]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(WIDTH, 0)
	_pool.mouse_filter = Control.MOUSE_FILTER_STOP
	_pool.tooltip_text = Keywords.wrapped(tr("keyword.commons.text"))
	note.mouse_filter = Control.MOUSE_FILTER_STOP
	note.tooltip_text = Keywords.wrapped(tr("keyword.audit.text"))
	for child: Control in [_pool, _rule, stepper, _preview, note, _declare]:
		box.add_child(child)
	add_child(box)
	box.add_child(_under_declare(box))
	visible = false


## Spacer under Declare so the button sits as far above the sheet's inner rule as it sits
## below the line above it.
func _under_declare(box: VBoxContainer) -> Control:
	var font: Font = note.get_theme_font("font")
	var gap_above: float = box.get_theme_constant("separation")
	gap_above += font.get_descent(note.get_theme_font_size("font_size"))
	var margin_inside_rule: float = get_theme_stylebox("panel").get_margin(SIDE_BOTTOM) - INNER_RULE
	var spacer: Control = Control.new()
	spacer.custom_minimum_size.y = maxf(
		gap_above - margin_inside_rule - box.get_theme_constant("separation"), 0.0
	)
	return spacer


## Starts the choice at `default_need` (the fair need), with `cap` as the most a declaration
## may claim and `lie_cost` as the Denunciation a caught lie costs.
func setup(default_need: int, cap: int, lie_cost: int) -> void:
	_true_need = default_need
	_need = default_need
	_cap = cap
	_lie_cost = lie_cost
	_show()


## Shows the panel for a pool of `pool_units` shared with the teammate `mate`, with each
## claim audited at `audit_chance` (0 to 1). The last claim is kept. Declare takes focus;
## up and down change the claim.
func ask(pool_units: int, mate: String, audit_chance: float) -> void:
	_pool_units = pool_units
	_mate = mate
	_audit_percent = roundi(audit_chance * 100.0)
	_show()
	visible = true
	_declare.grab_focus()


## The Declare button.
func declare_button() -> Button:
	return _declare


## The need that Declare would send.
func value() -> int:
	return _need


## Share of the pool this claim asks for, in percent, against a fair teammate.
func percent() -> int:
	return NeedPanel.share_percent(_need, _true_need)


## Share of the pool, in percent, that `need` gets against `other`.
static func share_percent(need: int, other: int) -> int:
	if need + other <= 0:
		return 0
	return roundi(100.0 * need / (need + other))


## What this declaration pays the player if the teammate declares their true need.
func preview_share() -> int:
	return Banking.split(_pool_units, PackedInt64Array([_need, _true_need]))[0]


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_up", true):
		_step(1)
	elif event.is_action_pressed("ui_down", true):
		_step(-1)
	else:
		return
	get_viewport().set_input_as_handled()


func _step(amount: int) -> void:
	_need = clampi(_need + amount, 0, _cap)
	_show()


func _show() -> void:
	shown.text = tr("need.percent").format({"percent": percent()})
	_less.disabled = _need <= 0
	more.disabled = _need >= _cap
	_pool.text = tr("need.pool").format({"pool": Strings.score(_pool_units)})
	_rule.text = tr("need.rule").format({"name": _mate})
	var your_share: int = preview_share()
	_preview.text = (
		tr("need.preview")
		. format(
			{
				"name": _mate,
				"yours": Strings.score(your_share),
				"theirs": Strings.score(_pool_units - your_share),
			}
		)
	)
	var is_lie: bool = _need > _true_need
	shown.add_theme_color_override("font_color", ScreenKit.SEAL if is_lie else ScreenKit.INK)
	note.add_theme_color_override("font_color", ScreenKit.SEAL if is_lie else ScreenKit.INK)
	if is_lie:
		note.text = tr("need.lie").format({"rise": _lie_cost, "chance": _audit_percent})
	elif _need < _true_need:
		note.text = tr("need.less").format({"name": _mate})
	else:
		note.text = tr("need.honest").format({"chance": _audit_percent})
	_fit.call_deferred()


## Shrinks the sheet to its text and keeps it centred. Wrapped labels know their height only
## after layout, so this runs a frame after the text changes.
func _fit() -> void:
	for _pass: int in 2:
		reset_size()
		if center != Vector2.ZERO:
			position = center - size / 2.0
		if foot > 0.0:
			position.y = maxf(minf(position.y, foot - size.y), head)
		if not is_inside_tree():
			return
		await get_tree().process_frame
