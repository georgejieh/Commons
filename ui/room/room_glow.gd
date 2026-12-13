class_name RoomGlow
extends Control
## Gold glow behind a pressable control while it is hovered or focused, drawn as rings of
## copies of the control's shape through an alpha-only shader. The tutorial can widen it
## (call_out), restrict which glows show (hold) or suppress hover glows (steer).

## Shader that keeps a shape's alpha and tints it the glow colour.
const SHADER: Shader = preload("res://shaders/room_glow.gdshader")
## Group containing every glow, so hold() can redraw them all.
const GROUP: StringName = &"room_glows"

## Material shared by every glow, so they batch together.
static var _material: ShaderMaterial = null
## Material for a glow on cream paper, in the paper's amber.
static var _paper: ShaderMaterial = null
## While not empty, the only controls whose glows may show.
static var _held: Array[Control] = []
## True while a tutorial step calls attention to a control, so hover lights no other.
static var _steered: bool = false

## Draws the control's shape: shape.call(canvas_item: RID, offset: Vector2, color: Color)
## draws it shifted by `offset` pixels, with `color`'s alpha giving the strength.
var shape: Callable
## The control this glow is behind.
var thing: Control
## When valid, lit_by.call() returns whether the glow shows, replacing the hover and focus
## test. The setter must redraw the glow when the answer changes.
var lit_by: Callable = Callable()
## False for a glow that hover never lights, such as a card's cursor glow, which a tutorial
## step's call also leaves alone.
var hand_lit: bool = true
## Whether the pointer is over the control.
var _hovered: bool = false
## Whether the tutorial is calling attention to the control.
var _called: bool = false
## Seconds since the call began, driving the breathing.
var _time: float = 0.0


## Adds a glow as a child of `owner_control` at child index `at` among those drawn behind it,
## drawing its shape with `draws`.
static func behind(owner_control: Control, draws: Callable, at: int = 0) -> RoomGlow:
	var glow: RoomGlow = RoomGlow.new()
	glow.thing = owner_control
	glow.shape = draws
	glow.show_behind_parent = true
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.material = RoomGlow.shared()
	glow.add_to_group(GROUP)
	owner_control.add_child(glow)
	owner_control.move_child(glow, at)
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	owner_control.mouse_entered.connect(glow._hover.bind(true))
	owner_control.mouse_exited.connect(glow._hover.bind(false))
	owner_control.focus_entered.connect(glow.queue_redraw)
	owner_control.focus_exited.connect(glow.queue_redraw)
	# The control redraws when enabled or disabled, and the glow follows.
	owner_control.draw.connect(glow.queue_redraw)
	return glow


## The material shared by every glow.
static func shared() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	_material.set_shader_parameter("glow", RoomKit.ROOM.glow_color)
	return _material


## Material for a glow on cream paper, using StoreRoom.glow_paper_color since gold matches
## the paper.
static func on_paper() -> ShaderMaterial:
	if _paper == null:
		_paper = ShaderMaterial.new()
		_paper.shader = SHADER
	_paper.set_shader_parameter("glow", RoomKit.ROOM.glow_paper_color)
	return _paper


## Restricts glows to the given controls (each by its own rule) and redraws every glow. An
## empty array lets every glow show again.
static func hold(things: Array[Control]) -> void:
	if things == _held:
		return
	_held = things.duplicate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.call_group(GROUP, "queue_redraw")


## While `on`, hover lights no control; only focus does. Redraws every glow when it changes.
static func steer(on: bool) -> void:
	if on == _steered:
		return
	_steered = on
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.call_group(GROUP, "queue_redraw")


func _ready() -> void:
	set_process(_called and not UiMotion.reduced())


## Starts or stops calling attention to the control with a wider glow that breathes unless
## motion is reduced.
func call_out(on: bool) -> void:
	_called = on
	_time = 0.0
	self_modulate.a = 1.0
	set_process(on and not UiMotion.reduced())
	queue_redraw()


## True while attention is being called to the control.
func is_called() -> bool:
	return _called


## True while the glow shows: the control is enabled and is called, hovered or focused. While
## steering, only focus counts; it is hidden when held to other controls.
func lit() -> bool:
	var button: BaseButton = thing as BaseButton
	if button != null and button.disabled:
		return false
	if not _held.is_empty() and not _held.has(thing):
		return false
	if _called:
		return true
	if hand_lit and _steered:
		return thing.has_focus()
	if lit_by.is_valid():
		return bool(lit_by.call())
	return _hovered or thing.has_focus()


## Copies of the shape to draw, nearest ring first, as an offset in pixels (x, y) and a
## strength from 0 to 1 (z).
func copies() -> Array[Vector3]:
	# Seeded by the button text so each glow is uneven in its own way, the same each draw.
	var button: Button = thing as Button
	return GlowFalloff.copies(button.text.hash() if button != null else 0, _called)


## Copies of a resting glow with unevenness from `seed_value`, as copies() returns, for
## glows drawn by something other than a RoomGlow.
static func copies_for(seed_value: int) -> Array[Vector3]:
	return GlowFalloff.copies(seed_value, false)


func _draw() -> void:
	if not lit() or not shape.is_valid():
		return
	var canvas_item: RID = get_canvas_item()
	for copy: Vector3 in copies():
		shape.call(canvas_item, Vector2(copy.x, copy.y), Color(1.0, 1.0, 1.0, copy.z))


## Breathing swings the glow's overall opacity; the copies are not redrawn.
func _process(delta: float) -> void:
	_time += delta
	var room: StoreRoom = RoomKit.ROOM
	var swing: float = 0.5 + 0.5 * cos(_time * TAU / room.glow_call_breath)
	self_modulate.a = lerpf(room.glow_call_low, 1.0, swing)


func _hover(on: bool) -> void:
	_hovered = on
	queue_redraw()
