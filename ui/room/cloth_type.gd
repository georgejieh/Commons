class_name ClothType
extends BannerLine
## Type set into painted cloth (ADR 0045): a line of the game's own letters hung on the
## cloth's line as the banner's are (Sag), each letter on it and leaning with it, in one
## pass of brushed ink the cloth shows through (shaders/cloth_ink.gdshader), with no
## outline and no fill. It shares the banner line's setting and differs only in how a
## letter is inked, so it is one of them. It takes no input.

## The shader that inks a letter as a dry brush does.
const SHADER: Shader = preload("res://shaders/cloth_ink.gdshader")


## Words at a size in pixels, in an ink whose alpha is how much of it lies on the cloth at
## the most, brushed as dry as dry says, from 0 to 1.
func _init(words: String, size_px: int, ink: Color, dry: float) -> void:
	super(words, size_px)
	var brushed: ShaderMaterial = ShaderMaterial.new()
	brushed.shader = SHADER
	brushed.set_shader_parameter("ink", ink)
	brushed.set_shader_parameter("dry", dry)
	material = brushed


func _draw() -> void:
	var font: Font = _font()
	var foot: float = ScreenKit.CAPITALS * px / 2.0
	for letter: int in _set.size():
		var wide: float = _set[letter].y
		var across: float = _set[letter].x + wide / 2.0
		var stands: Vector2 = on_line(across)
		draw_set_transform(Vector2(across, stands.x), stands.y, Vector2.ONE)
		# A letter's place is the seed of its own dry patches.
		var seed_ink: Color = Color(float(letter + 1) / (_set.size() + 1), 1.0, 1.0)
		draw_char(font, Vector2(-wide / 2.0, foot), text[letter], px, seed_ink)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
