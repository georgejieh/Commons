class_name ClipPortrait
extends ColorRect
## A villager's portrait as held on a registration card: the picture inside a keyline of the
## card's old paper (gold for the landlord), under a bulldog clip whose foot overlaps the top
## of the keyline. Wang's slip in the tutorial wears the same portrait.

## Shader that drains the picture of its colour.
const DRAIN: Shader = preload("res://shaders/drain.gdshader")

## Keyline width around the picture, in pixels.
const KEYLINE: float = 4.0
## Share of the clip's height that overlaps the top of the keyline.
const CLIP_FOOT: float = 0.6

## The picture inside the keyline.
var picture: TextureRect = TextureRect.new()

var _clip: Control = Control.new()


## Creates a portrait for a picture of size `picture_size`, framed by the keyline on every side.
func _init(picture_size: Vector2) -> void:
	custom_minimum_size = picture_size + Vector2.ONE * KEYLINE * 2.0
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


## Shows the landlord's gold keyline, or the card's paper.
func show_landlord(is_landlord: bool) -> void:
	color = ScreenKit.HINT if is_landlord else ScreenKit.OLD_PAPER


## Drains the picture to `keep` of its colour and `dark` of its light; with both at 1 it
## shows unchanged.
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


## How much of the picture's colour shows: 1 when it is not drained.
func colour_kept() -> float:
	var drained: ShaderMaterial = picture.material as ShaderMaterial
	return 1.0 if drained == null else float(drained.get_shader_parameter("keep"))


## The clip's rect, in the portrait's pixels.
func clip_rect() -> Rect2:
	var clip_size: float = TableDesk.DESK.card_clip
	return RailSlip.clip_rect(Vector2(size.x / 2.0, clip_size * CLIP_FOOT), clip_size)


## The picture inside the keyline, in the portrait's pixels.
func picture_rect() -> Rect2:
	return Rect2(Vector2.ONE * KEYLINE, size - Vector2.ONE * KEYLINE * 2.0)


func _draw_clip() -> void:
	var clip_size: float = TableDesk.DESK.card_clip
	RailSlip.clip(_clip.get_canvas_item(), Vector2(size.x / 2.0, clip_size * CLIP_FOOT), clip_size)
