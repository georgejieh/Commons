class_name ClipPortrait
extends ColorRect
## A villager's portrait as it is held on a registration card (ADR 0046): the picture
## inside a keyline of the card's old paper (the landlord's in gold), under the store's
## bulldog clip, whose foot lies over the keyline's top. Wang's slip in the arrival wears
## the same, so the face that speaks there is the one on his card.

## Drains the picture of its colour (shaders/drain.gdshader).
const DRAIN: Shader = preload("res://shaders/drain.gdshader")

## The keyline round the picture, in pixels.
const KEYLINE: float = 4.0
## The clip's foot lies this share of its height under the keyline's top.
const CLIP_FOOT: float = 0.6

## The picture inside the keyline.
var picture: TextureRect = TextureRect.new()

var _clip: Control = Control.new()


## A portrait whose picture is face, framed by the keyline at each side.
func _init(face: Vector2) -> void:
	custom_minimum_size = face + Vector2.ONE * KEYLINE * 2.0
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	color = ScreenKit.OLD_PAPER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(KEYLINE)
	)
	add_child(picture)
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.draw.connect(_draw_clip)
	add_child(_clip)


## Wears the landlord's gold keyline, or the card's paper.
func show_landlord(is_landlord: bool) -> void:
	color = ScreenKit.HINT if is_landlord else ScreenKit.OLD_PAPER


## Drains the picture to keep of its colour and dark of its light, or with keep at 1 and
## dark at 1 shows it as it is.
func drain(keep: float, dark: float) -> void:
	if is_equal_approx(keep, 1.0) and is_equal_approx(dark, 1.0):
		picture.material = null
		return
	var drained: ShaderMaterial = picture.material as ShaderMaterial
	if drained == null:
		drained = ShaderMaterial.new()
		drained.shader = DRAIN
		picture.material = drained
	drained.set_shader_parameter("keep", keep)
	drained.set_shader_parameter("dark", dark)


## How much of the picture's colour shows now: 1 when it is not drained.
func colour_kept() -> float:
	var drained: ShaderMaterial = picture.material as ShaderMaterial
	return 1.0 if drained == null else float(drained.get_shader_parameter("keep"))


## The box the clip takes, in the portrait's pixels.
func clip_rect() -> Rect2:
	var clip: float = TableDesk.DESK.card_clip
	return RailSlip.clip_rect(Vector2(size.x / 2.0, clip * CLIP_FOOT), clip)


## The picture inside the keyline, in the portrait's pixels.
func picture_rect() -> Rect2:
	return Rect2(Vector2.ONE * KEYLINE, size - Vector2.ONE * KEYLINE * 2.0)


## The clip holding the portrait to its paper, its foot over the portrait's top.
func _draw_clip() -> void:
	var clip: float = TableDesk.DESK.card_clip
	RailSlip.clip(_clip.get_canvas_item(), Vector2(size.x / 2.0, clip * CLIP_FOOT), clip)
