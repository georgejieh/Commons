class_name RoomGlow
extends Control
## The soft gold glow behind a pressable thing in a room (ADR 0044) while the hand is on it
## or it has the focus: the thing's own shape, drawn a few times round itself in the glow's
## gold, nearer copies stronger, behind the thing. So it follows a tag's cut, a seal's round
## or a door's leaf and is never a line or a box. Its rings are a pixel apart, so it falls
## off with no tier (GlowFalloff). One small shader keeps only the shape's alpha. It is
## drawn again only when the thing's state changes; while lit it is one batch of
## GlowFalloff.DIRECTIONS copies a ring, about the thing's area each (140 for the hand's
## glow, 260 called), and nothing while unlit. As the village spoils the glow grows patchy
## round its thing, as light through dirty glass. A card under the keyboard's or the pad's
## cursor glows the same way, lit by its own rule. The arrival calls the player to a thing
## with the same glow (call_out): it reaches further and breathes, its strength swung by
## its own modulate each frame and its copies drawn once, and stands still under reduced
## motion. While the arrival holds the player to its "Got it" (hold), only the
## things it holds to may glow, so no other light shows. While a step calls the player to a
## thing (steer), the hand lights no other thing, only the focus does: the step's light is
## the one on the desk. A control that is off never glows, called or not.

## The shader that keeps a shape's alpha and gives it the glow's gold.
const SHADER: Shader = preload("res://shaders/room_glow.gdshader")
## The group every glow is in, so a hold redraws them all.
const GROUP: StringName = &"room_glows"

## One material for every glow, so all of them batch alike.
static var _material: ShaderMaterial = null
## The same for a glow on cream paper, in the paper's amber.
static var _paper: ShaderMaterial = null
## While not empty, the only things whose glows may show.
static var _held: Array[Control] = []
## True while a step calls the player to a thing, so the hand lights no other.
static var _steered: bool = false

## Draws the thing's shape on to: shape.call(to: RID, offset: Vector2, strength: Color), the
## shape moved by offset in pixels and drawn in strength, whose alpha is how strong.
var shape: Callable
## What the glow is behind and answers.
var thing: Control
## When set, says whether the glow shows in place of the hand and the focus: lit_by.call()
## returns a bool. Whoever sets it redraws the glow when its answer changes.
var lit_by: Callable = Callable()
## False for a glow the hand never lights, as a card's under the cursor, which a step's call
## leaves alone.
var hand_lit: bool = true
## Whether the hand is on the thing.
var _hovered: bool = false
## Whether the arrival is calling the player to the thing.
var _called: bool = false
## Seconds the thing has been called to, which the breath is drawn from.
var _time: float = 0.0


## A glow behind on, drawing its shape with draws, as on's child at index at among those
## drawn behind it.
static func behind(on: Control, draws: Callable, at: int = 0) -> RoomGlow:
	var made: RoomGlow = RoomGlow.new()
	made.thing = on
	made.shape = draws
	made.show_behind_parent = true
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.material = RoomGlow.shared()
	made.add_to_group(GROUP)
	on.add_child(made)
	on.move_child(made, at)
	made.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	on.mouse_entered.connect(made._hover.bind(true))
	on.mouse_exited.connect(made._hover.bind(false))
	on.focus_entered.connect(made.queue_redraw)
	on.focus_exited.connect(made.queue_redraw)
	# The thing redraws as it goes off or on, which the glow follows.
	on.draw.connect(made.queue_redraw)
	return made


## The material every glow draws with.
static func shared() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	_material.set_shader_parameter("glow", RoomKit.ROOM.glow_color)
	return _material


## The material a glow on cream paper draws with: the paper's amber
## (StoreRoom.glow_paper_color), since the desk's gold is the paper's own colour.
static func on_paper() -> ShaderMaterial:
	if _paper == null:
		_paper = ShaderMaterial.new()
		_paper.shader = SHADER
	_paper.set_shader_parameter("glow", RoomKit.ROOM.glow_paper_color)
	return _paper


## Lets only these things' glows show, by their own rules, and redraws every glow; none
## lets every glow show again.
static func hold(things: Array[Control]) -> void:
	if things == _held:
		return
	_held = things.duplicate()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.call_group(GROUP, "queue_redraw")


## While on, a step calls the player to a thing: no other thing glows for the hand on it,
## only for the focus, and every glow is redrawn when it changes.
static func steer(on: bool) -> void:
	if on == _steered:
		return
	_steered = on
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.call_group(GROUP, "queue_redraw")


func _ready() -> void:
	set_process(_called and not UiMotion.reduced())


## Calls the player to the thing, or stops: the glow shows whatever the hand and the
## focus are on, wider, and breathes unless motion is reduced.
func call_out(on: bool) -> void:
	_called = on
	_time = 0.0
	self_modulate.a = 1.0
	set_process(on and not UiMotion.reduced())
	queue_redraw()


## True while the player is called to the thing.
func is_called() -> bool:
	return _called


## True while the glow shows: the thing is on, and the player is called to it, or the hand
## is on it or it has the focus; while a step calls the player to another thing, only the
## focus lights it; never while the arrival holds the player to other things.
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


## Where the copies of the shape are drawn, nearest ring first: an offset in pixels (x and
## y) and a strength from 0 to 1 (z).
func copies() -> Array[Vector3]:
	# Each thing's glow is uneven in its own way, the same each time it is drawn.
	var button: Button = thing as Button
	return GlowFalloff.copies(button.text.hash() if button != null else 0, _called)


## The copies of a resting glow whose unevenness is drawn from seeded, as copies() gives
## them, for a glow drawn by something that is not a RoomGlow.
static func copies_for(seeded: int) -> Array[Vector3]:
	return GlowFalloff.copies(seeded, false)


func _draw() -> void:
	if not lit() or not shape.is_valid():
		return
	var to: RID = get_canvas_item()
	for copy: Vector3 in copies():
		shape.call(to, Vector2(copy.x, copy.y), Color(1.0, 1.0, 1.0, copy.z))


## The breath swings the glow's own strength; its copies stay as drawn.
func _process(delta: float) -> void:
	_time += delta
	var room: StoreRoom = RoomKit.ROOM
	var swing: float = 0.5 + 0.5 * cos(_time * TAU / room.glow_call_breath)
	self_modulate.a = lerpf(room.glow_call_low, 1.0, swing)


func _hover(on: bool) -> void:
	_hovered = on
	queue_redraw()
