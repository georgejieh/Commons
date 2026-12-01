class_name WornInk
extends RefCounted
## Ink that wears with the corruption stage (ADR 0045): type drawn with its material loses
## a little of its ink in small drop-outs and has a rougher edge, a little at stage 0 and
## more at each stage (BowlGrime.wear), by a grain that lies still on the page, so nothing
## moves and reduced motion sees the same picture. The grain is one seeded tile of noise
## made once; a share of ink dropped is a level of it, so the share is exact and a test can
## read how wide the widest drop-out is.

## The shader that wears whatever is drawn with it.
const SHADER: Shader = preload("res://shaders/worn_ink.gdshader")
## The grain's tile, in texels each way. The grain is how far each texel is from the
## nearest of a scatter of points, so its lowest levels are small round spots that never
## join into a line.
const SIZE: int = 256
## The seed of the scatter, so the grain is the same every time it is made.
const SEED: int = 4421
## How close the scatter's points lie: about four texels apart.
const FREQUENCY: float = 0.25
## How far each point strays from an even grid, from 0 to 1.
const JITTER: float = 0.7
## A draw whose lightest channel is under this is ink, for a thing that is not all ink.
const INK_UNDER: float = 0.3

static var _grain: ImageTexture = null
## Every value of the grain, sorted, for the level a share of it lies under.
static var _levels: PackedFloat32Array = []


## The grain as a picture, for the shader and for tests.
static func grain() -> ImageTexture:
	if _grain == null:
		var tile: Image = noise().get_seamless_image(SIZE, SIZE)
		_grain = ImageTexture.create_from_image(tile)
		for y: int in SIZE:
			for x: int in SIZE:
				_levels.append(tile.get_pixel(x, y).r)
		_levels.sort()
	return _grain


## The noise the grain is a tile of, for tests.
static func noise() -> FastNoiseLite:
	var made: FastNoiseLite = FastNoiseLite.new()
	made.noise_type = FastNoiseLite.TYPE_CELLULAR
	made.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	made.cellular_jitter = JITTER
	made.fractal_type = FastNoiseLite.FRACTAL_NONE
	made.seed = SEED
	made.frequency = FREQUENCY
	return made


## The level a share of the grain lies under.
static func level(share: float) -> float:
	grain()
	return _levels[clampi(int(share * _levels.size()), 0, _levels.size() - 1)]


## How worn type is now, from 0 at stage 0 to 1 at the last stage.
static func worn() -> float:
	return inverse_lerp(BowlGrime.BASE_WEAR, 1.0, BowlGrime.wear())


## The material that wears what is drawn with it. drop is the share of ink dropped out and
## rough how far an edge is shoved, in pixels of a 1920-wide page, each at stage 0 (x) and
## at the last stage (y); wear is how much ink a drop-out keeps (x) and how many pixels of
## a 1920-wide page a grain covers (y). With only_ink, whatever is drawn lighter than ink is
## left alone: a board's wood under its words.
static func material(
	drop: Vector2, rough: Vector2, wear: Vector2, only_ink: bool
) -> ShaderMaterial:
	var made: ShaderMaterial = ShaderMaterial.new()
	var now: float = worn()
	made.shader = SHADER
	made.set_shader_parameter("grain", grain())
	made.set_shader_parameter("grain_size", float(SIZE))
	made.set_shader_parameter("cell", wear.y)
	made.set_shader_parameter("drop", level(lerpf(drop.x, drop.y, now)))
	made.set_shader_parameter("thin", wear.x)
	made.set_shader_parameter("rough", lerpf(rough.x, rough.y, now))
	made.set_shader_parameter("only_under", INK_UNDER if only_ink else 2.0)
	return made
