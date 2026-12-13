class_name TutorialLayer
extends Control
## The tutorial overlay drawn above every screen it plays on: the slip, the target glow
## (TutorialGlow), the Skip button and the final "Begin your first year" button. It reads the
## director and screen and sends nothing to the run. Screens name targets through guide methods
## such as tutorial_target(key), tutorial_rects(key), tutorial_avoid(), tutorial_place(slip)
## and tutorial_skip(extent).

## Draw order above the highest piece a screen lifts (the envelope overlay's 4).
const DRAW_ORDER: int = 5
## Margins of the "Begin your first year" button from the screen's right and bottom edges.
const BEGIN_CORNER: Vector2 = Vector2(32.0, 14.0)

var _app: App = null
var _director: TutorialDirector = null
var _slip: TutorialSlip = TutorialSlip.new()
var _glow: TutorialGlow = TutorialGlow.new()
var _skip: PropButton = PropButton.new("", "", PropButton.Opens.ON_HOVER, false)
var _begin: Button = ScreenKit.button("", CommonsTheme.PRIMARY)
var _confirm: SkipConfirm = SkipConfirm.new()
## The step and target the focus was last moved to, so it moves only when they change.
var _focused: String = ""
## The controls the step lights, whose glows are looked up when they change, not every frame.
var _called_on: Array[Control] = []
## Those controls' own glows, used instead of an outline glow.
var _called: Array[RoomGlow] = []
## Keys of the steps that may reuse the slip's last top left corner, and that corner.
var _stood_for: Array[String] = []
var _stood_at: Vector2 = Vector2.ZERO
## True from a follow-up's start until "Got it" has taken the focus.
var _focus_go_on: bool = false
## The control that had the focus when "Got it" took it; it gets it back afterwards.
var _before_go_on: Control = null


func _ready() -> void:
	# Set offsets too: anchors alone leave a new control with zero size.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = DRAW_ORDER
	for child: Control in [_glow, _slip, _begin, _skip, _confirm]:
		add_child(child)
	_skip.text = tr("tutorial.skip")
	RoomKit.set_words([_skip] as Array[Control], TableHud.MENU_SIZE)
	_skip.pressed.connect(_confirm.ask)
	_begin.text = tr("tutorial.begin")
	# On the room's dark wood: the desk's gold, not the paper's amber.
	_begin.add_theme_stylebox_override("focus", CommonsTheme.focus_light(false))
	_begin.pressed.connect(_on_begin)
	_confirm.skipped.connect(func() -> void: _app.arrival.skip())
	_slip.go_on.pressed.connect(_on_go_on)
	# "Got it" lies on the slip's cream paper, where the desk's gold does not show.
	var ready_glow: RoomGlow = _slip.go_on.glow()
	ready_glow.material = RoomGlow.on_paper()
	ready_glow.lit_by = _go_on_lit
	for changed: Signal in [
		_skip.mouse_entered, _skip.mouse_exited, _skip.focus_entered, _skip.focus_exited
	]:
		changed.connect(ready_glow.queue_redraw)
	_begin.visible = false
	visible = false


## Starts showing the tutorial that `director` walks through.
func attach(app: App, director: TutorialDirector) -> void:
	_app = app
	_director = director
	_focused = ""
	director.changed.connect(_on_changed)
	director.refused.connect(_slip.refuse)
	director.refused.connect(func() -> void: _focus_target.call_deferred())
	_slip.set_face(app.seat_portrait(1, TutorialSlip.FACE))
	visible = true
	_on_changed()


## Stops showing the tutorial and hides every part of it.
func detach() -> void:
	_director = null
	RoomGlow.hold([])
	RoomGlow.steer(false)
	_confirm.visible = false
	_call_out([])
	_glow.light([])
	_slip.say("")
	_begin.visible = false
	visible = false


## Called when the app shows a screen. Every screen but the table reports the run's state at
## once; the table reports when its events have played out.
func on_screen(screen_id: String) -> void:
	# A page takes the focus as it opens; a follow-up still showing takes it back.
	_focus_go_on = _focus_go_on or _slip.go_on.visible
	if _director != null and screen_id != ScreenId.TABLE and _app.controller.has_run():
		_director.ready(screen_id, _app.controller.awaiting())


## Wang's slip, for tests.
func slip() -> TutorialSlip:
	return _slip


## The glow on the step's target, for tests.
func glow() -> TutorialGlow:
	return _glow


## The Skip button, for tests.
func skip_button() -> Button:
	return _skip


## The "Begin your first year" button, for the tutorial walk.
func begin_button() -> Button:
	return _begin


## The confirmation asked before the tutorial is skipped, for tests.
func confirm() -> SkipConfirm:
	return _confirm


func _on_changed() -> void:
	if _director == null:
		return
	var key: String = _director.line_key()
	_slip.say(tr(key) if not key.is_empty() else "")
	_begin.visible = _director.highlight() == "begin"
	var step_key: String = "%d:%s" % [_director.index(), _director.highlight()]
	if _director.phase() == TutorialDirector.Phase.PROMPT and step_key != _focused:
		_focused = step_key
		_focus_target.call_deferred()
	# A follow-up stays until the player dismisses it, never on a timer.
	var held: bool = _director.is_held()
	if held != _slip.go_on.visible:
		_slip.show_go_on(held)
		_focus_go_on = held
		if not held:
			_give_focus_back()
		var held_to: Array[Control] = []
		if held:
			held_to = [_slip.go_on, _skip]
		RoomGlow.hold(held_to)
	_layout()


# Enter, Space or a pad's A presses "Got it" while it shows, wherever the focus is. The
# skip confirmation keeps its own keys while it is up.
func _input(event: InputEvent) -> void:
	if _confirm.is_asking() or not _slip.go_on.is_visible_in_tree():
		return
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_on_go_on()


# A layer freed mid-tutorial lets every glow show again.
func _exit_tree() -> void:
	RoomGlow.hold([])
	RoomGlow.steer(false)


# Returns the focus to the control that had it before "Got it", until the next step moves
# it to its target (_focus_target).
func _give_focus_back() -> void:
	var previous_focus: Control = _before_go_on
	_before_go_on = null
	var current_focus: Control = get_viewport().gui_get_focus_owner()
	if current_focus != null and current_focus != _slip.go_on:
		return
	if (
		is_instance_valid(previous_focus)
		and previous_focus.is_visible_in_tree()
		and previous_focus.focus_mode != FOCUS_NONE
	):
		previous_focus.grab_focus()


# "Got it" is lit while it shows, unless Skip is hovered or focused.
func _go_on_lit() -> bool:
	return _slip.go_on.is_visible_in_tree() and not (_skip.has_focus() or _skip.is_hovered())


func _on_go_on() -> void:
	if _director != null:
		_director.release()


# Lays out every frame while the tutorial runs, since a step's target can move (such as
# cards being dealt).
func _process(_delta: float) -> void:
	if _director != null:
		_layout()


# Lights the target on the current screen and places the slip beside it, or at its home.
func _layout() -> void:
	var size_now: Vector2 = get_viewport_rect().size
	var guide: Object = _guide()
	var plate: Rect2 = RackLine.page_corner(RackLine.plate_size(_skip.get_theme_font("font")))
	if _skip.plate_least != plate.size:
		_skip.plate_least = plate.size
	_skip.size = plate.size
	_skip.position = plate.position
	if guide != null and guide.has_method("tutorial_skip"):
		var skip_rect: Rect2 = guide.call("tutorial_skip", plate.size)
		_skip.position = skip_rect.position
	var menu_open: bool = _app.menu_is_open()
	if guide != null and guide.has_method("tutorial_hidden"):
		menu_open = menu_open or bool(guide.call("tutorial_hidden"))
	_dim_skip(guide, menu_open)
	_begin.reset_size()
	_begin.position = size_now - _begin.size - BEGIN_CORNER
	if guide != null and guide.has_method("tutorial_begin"):
		_begin.position = guide.call("tutorial_begin", _begin.size)
	var showing: bool = not menu_open and _app.switcher.current_id() == _director.screen()
	_slip.visible = showing and not _slip.line().is_empty()
	if _focus_go_on and _slip.go_on.is_visible_in_tree():
		_focus_go_on = false
		var previous_focus: Control = get_viewport().gui_get_focus_owner()
		if previous_focus != _slip.go_on:
			_before_go_on = previous_focus
		_slip.go_on.grab_focus()
	var key: String = _director.highlight() if showing else ""
	_glow.light(_targets(guide, key))
	_glow.on_paper = _on_paper(guide, key)
	_call_out(_things(guide, key))
	_glow.framed = _called.is_empty() and not _lights_itself(guide, key)
	# The step's glow is the only one on the screen while it shows.
	RoomGlow.steer(not _glow.lit().is_empty() or not _called_on.is_empty())
	# A screen-defined home keeps the slip's top fixed, so a taller line grows downward.
	if guide != null and guide.has_method("tutorial_place"):
		if bool(guide.call("tutorial_place", _slip)):
			return
	_slip.set_width(TutorialSlip.WIDTH)
	_slip.set_most_tall(INF)
	# A follow-up held between steps lights nothing: the slip sits by what the next prompt
	# will light, or just stays on screen when there is none.
	var target: Rect2 = _glow.lit_area()
	for rect: Rect2 in _targets(guide, _director.coming() if showing else ""):
		target = rect if not target.has_area() else target.merge(rect)
	if not target.has_area():
		_slip.keep_on(size_now)
		return
	var avoid: Array[Rect2] = []
	if guide != null and guide.has_method("tutorial_avoid"):
		avoid.assign(guide.call("tutorial_avoid"))
	# A line keeps the corner of the previous line on its page while it stays clear; else it is
	# placed again each frame as the page settles, and passes its corner on.
	var is_prompt: bool = _director.phase() == TutorialDirector.Phase.PROMPT
	var line: String = _stood_by() + (" ask" if is_prompt else " then")
	var next_key: String = "%s %d ask" % [_app.switcher.current_id(), _director.index()]
	next_key = _stood_by() + " then" if is_prompt else next_key
	var kept: bool = _stood_for.has(line) and _slip.stand_at(_stood_at, target, avoid, size_now)
	if not kept:
		_slip.place(target, avoid, size_now)
		_stood_at = _slip.global_position
	_stood_for.assign([line, next_key] if kept else [next_key])


# Key of the current page and the step whose line the slip shows: a prompt's, or a
# follow-up's, which belongs to the previous step.
func _stood_by() -> String:
	var step: int = _director.index()
	if _director.phase() in [TutorialDirector.Phase.BETWEEN, TutorialDirector.Phase.DONE]:
		step -= 1
	return "%s %d" % [_app.switcher.current_id(), step]


# The object that answers tutorial_* calls for the current screen: the screen itself, or
# the table's tutorial guide.
func _guide() -> Object:
	var screen: Node = _app.switcher.current()
	if screen == null:
		return null
	if screen is TableScreen:
		return (screen as TableScreen).tutorial
	return screen


# Screen-space rectangles of the step's targets on the current screen.
func _targets(guide: Object, key: String) -> Array[Rect2]:
	var found: Array[Rect2] = []
	if key.is_empty() or guide == null:
		return found
	if key == "begin":
		found.append(_begin.get_global_rect())
	elif guide.has_method("tutorial_rects"):
		found.assign(guide.call("tutorial_rects", key))
	elif _thing(guide, key) != null:
		found.append(UiMotion.lifted(_thing(guide, key)))
	return found


# True when the screen says the step's target is on cream paper.
func _on_paper(guide: Object, key: String) -> bool:
	if key.is_empty() or guide == null or not guide.has_method("tutorial_on_paper"):
		return false
	return bool(guide.call("tutorial_on_paper", key))


# The control the step lights, when the screen names one and it is visible.
func _thing(guide: Object, key: String) -> Control:
	if key.is_empty() or guide == null or not guide.has_method("tutorial_target"):
		return null
	var control: Control = guide.call("tutorial_target", key)
	return control if control != null and control.is_visible_in_tree() else null


# Controls the step lights with their own glows: those the screen names, or its named
# control when it is a room prop or the door. Cards and tags on cream paper use the outline
# glow instead, since the gold does not show there.
func _things(guide: Object, key: String) -> Array[Control]:
	var found: Array[Control] = []
	if key.is_empty() or guide == null:
		return found
	if guide.has_method("tutorial_things"):
		found.assign(guide.call("tutorial_things", key))
		return found
	var thing: Control = _thing(guide, key)
	if thing is PropButton or thing is RoomDoor:
		found.append(thing)
	return found


# Turns on the own glows of `things` and releases those of the previous targets.
func _call_out(things: Array[Control]) -> void:
	var valid_things: Array[Control] = []
	for thing: Control in _called_on:
		if is_instance_valid(thing):
			valid_things.append(thing)
	if things == valid_things and valid_things.size() == _called_on.size():
		return
	for lamp: RoomGlow in _called:
		if is_instance_valid(lamp):
			lamp.call_out(false)
	_called.clear()
	_called_on = things.duplicate()
	for thing: Control in things:
		for found: Node in thing.find_children("*", "RoomGlow", true, false):
			(found as RoomGlow).call_out(true)
			_called.append(found as RoomGlow)


# True while the step's target has the focus and a focus light, so one light shows.
func _lights_itself(guide: Object, key: String) -> bool:
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused == null or not CommonsTheme.is_light(focused.get_theme_stylebox("focus")):
		return false
	var target: Control = _begin if key == "begin" else _thing(guide, key)
	return target != null and (target == focused or target.is_ancestor_of(focused))


# Dims Skip with Menu when the screen's sheet darkens the desk, and disables it there or
# when `covered` by a menu.
func _dim_skip(guide: Object, covered: bool) -> void:
	var dark: Color = Color(CheatSheet.DIM, 0.0)
	if guide != null and guide.has_method("tutorial_dim"):
		dark = guide.call("tutorial_dim")
	var shade: Color = Color.WHITE.lerp(Color(dark, 1.0), dark.a)
	if _skip.modulate != shade:
		_skip.modulate = shade
	var is_open: bool = dark.a <= 0.0 and not covered
	_skip.mouse_filter = Control.MOUSE_FILTER_STOP if is_open else Control.MOUSE_FILTER_IGNORE
	_skip.focus_mode = Control.FOCUS_ALL if is_open else Control.FOCUS_NONE


# Moves keyboard and gamepad focus to the step's target button, when a step starts and after
# a refused action.
func _focus_target() -> void:
	if _director == null:
		return
	var key: String = _director.highlight()
	if key == "begin":
		_begin.grab_focus()
		return
	var guide: Object = _guide()
	if guide == null or not guide.has_method("tutorial_target"):
		return
	var control: Control = guide.call("tutorial_target", key)
	if control == null:
		return
	var button: Button = control as Button
	if button == null:
		for found: Node in control.find_children("*", "Button", true, false):
			if (found as Button).is_visible_in_tree():
				button = found as Button
				break
	if button != null and button.focus_mode != Control.FOCUS_NONE:
		button.grab_focus()


func _on_begin() -> void:
	_app.arrival.attempt("begin")
