class_name RoomGlow
extends Control
## The soft gold glow behind a pressable thing in a room (ADR 0044) while the hand is on it
## or it has the focus: the thing's own shape, drawn a few times round itself in the glow's
## gold, nearer copies stronger, behind the thing. So it follows a tag's cut, a seal's round
## or a door's leaf and is never a line or a box. One small shader keeps only the shape's
## alpha. It is drawn again only when the thing's state changes; while lit it is one batch
## of DIRECTIONS copies a ring, about the thing's area each, and nothing while unlit. As
## the village spoils the glow grows patchy round its thing, as light through dirty glass.

## The shader that keeps a shape's alpha and gives it the glow's gold.
const SHADER: Shader = preload("res://shaders/room_glow.gdshader")
## How many directions round the thing each ring is drawn in.
const DIRECTIONS: int = 8

## One material for every glow, so all of them batch alike.
static var _material: ShaderMaterial = null

## Draws the thing's shape on to: shape.call(to: RID, offset: Vector2, strength: Color), the
## shape moved by offset in pixels and drawn in strength, whose alpha is how strong.
var shape: Callable
## What the glow is behind and answers.
var thing: Control
## Whether the hand is on the thing.
var _hovered: bool = false


## A glow behind on, drawing its shape with draws, as on's child at index at among those
## drawn behind it.
static func behind(on: Control, draws: Callable, at: int = 0) -> RoomGlow:
	var made: RoomGlow = RoomGlow.new()
	made.thing = on
	made.shape = draws
	made.show_behind_parent = true
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.material = RoomGlow.shared()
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


## True while the glow shows: the thing is on and the hand is on it or it has the focus.
func lit() -> bool:
	var button: BaseButton = thing as BaseButton
	if button != null and button.disabled:
		return false
	return _hovered or thing.has_focus()


## Where the copies of the shape are drawn, nearest ring first: an offset in pixels (x and
## y) and a strength from 0 to 1 (z).
func copies() -> Array[Vector3]:
	var room: StoreRoom = RoomKit.ROOM
	var worn: float = inverse_lerp(BowlGrime.BASE_WEAR, 1.0, BowlGrime.wear())
	var patchy: float = lerpf(room.glow_patchy.x, room.glow_patchy.y, clampf(worn, 0.0, 1.0))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	# Each thing's glow is uneven in its own way, the same each time it is drawn.
	var button: Button = thing as Button
	rng.seed = button.text.hash() if button != null else 0
	var made: Array[Vector3] = []
	var rings: int = room.glow_rings.size()
	for ring: int in rings:
		var reach: float = room.glow_reach * (ring + 1.0) / rings
		for direction: int in DIRECTIONS:
			var turn: float = TAU * (direction + 0.5 * (ring % 2)) / DIRECTIONS
			var at: Vector2 = Vector2.from_angle(turn) * reach
			var strength: float = room.glow_rings[ring] * (1.0 - patchy * rng.randf())
			made.append(Vector3(at.x, at.y, strength))
	return made


func _draw() -> void:
	if not lit() or not shape.is_valid():
		return
	var to: RID = get_canvas_item()
	for copy: Vector3 in copies():
		shape.call(to, Vector2(copy.x, copy.y), Color(1.0, 1.0, 1.0, copy.z))


func _hover(on: bool) -> void:
	_hovered = on
	queue_redraw()
