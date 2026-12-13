class_name Lighting
extends RefCounted
## 2D lighting for the table. A texture is lit by pairing it with its normal map, found by
## name (NORMALS). Only items on MASK receive the table light, so labels and controls are
## never lit.

## Light mask of the items the table light reaches.
const MASK: int = 2
## Normal map path format; `%s` is the texture's file name without extension.
const NORMALS: String = "res://art/normals/%s_n.png"
## Side length of a point light's glow texture, in pixels.
const LIGHT_TEXTURE_SIZE: int = 256


## `texture` paired with its normal map, or `texture` itself if it has none. Nothing is
## cached, so unused textures can be freed.
static func lit(texture: Texture2D) -> Texture2D:
	if texture == null or texture.resource_path.is_empty():
		return texture
	var normal_path: String = NORMALS % texture.resource_path.get_file().get_basename()
	if not ResourceLoader.exists(normal_path):
		return texture
	var canvas: CanvasTexture = CanvasTexture.new()
	canvas.diffuse_texture = texture
	canvas.normal_texture = load(normal_path)
	return canvas


## The diffuse texture inside a lit texture, or `texture` itself if not lit.
static func diffuse(texture: Texture2D) -> Texture2D:
	var canvas: CanvasTexture = texture as CanvasTexture
	return canvas.diffuse_texture if canvas != null else texture


## A point light built from `params`, lighting only items on MASK.
static func light(params: TableLight) -> PointLight2D:
	var point_light: PointLight2D = PointLight2D.new()
	var glow: GradientTexture2D = GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	glow.width = LIGHT_TEXTURE_SIZE
	glow.height = LIGHT_TEXTURE_SIZE
	var fade: Gradient = Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	glow.gradient = fade
	point_light.texture = glow
	point_light.color = params.color
	point_light.energy = params.energy
	point_light.height = params.height
	point_light.range_item_cull_mask = MASK
	return point_light
