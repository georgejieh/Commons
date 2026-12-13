class_name CardStock
extends RefCounted
## Shared card stock texture for every card face: the frame art with its four corners cut
## round, and the corner fade from stock to art on picture cards.

## Corner radii in pixels of a full-size card (120 by 168): top left, top right, bottom
## right, bottom left.
const CORNERS: Array[float] = [9.0, 8.0, 9.5, 8.5]
## Card size at full scale, which the corner radii are measured against.
const CARD: Vector2 = Vector2(120, 168)
## Share of the fade corner, from the corner, that stays solid.
const FADE_SOLID: float = 0.4
## Share of the fade corner at which the fade reaches zero; short of 1 so no edge shows over
## the art.
const FADE_GONE: float = 0.97
## Exponent of the fade's distance metric; above 2 the fade follows the corner's sides more
## squarely, keeping stock behind the whole rank and suit.
const FADE_ROUND: float = 4.0
## Stock strength at the end of the solid zone, from 0 to 1.
const FADE_START: float = 0.92
## Side of the fade texture in pixels; near the smallest corner drawn, so sampling does not
## skip pixels and show steps.
const FADE_TEXELS: int = 64

static var _stock: StyleBoxTexture = null
static var _stock_of: Texture2D = null
static var _fade: ImageTexture = null


## Lit card stock for the frame `art` with rounded corners; rebuilt only when the art changes.
static func frame(art: Texture2D) -> StyleBoxTexture:
	if _stock == null or _stock_of != art:
		_stock = StyleBoxTexture.new()
		var lit: Texture2D = Lighting.lit(art)
		var cut: Texture2D = cut_corners(Lighting.diffuse(lit))
		var canvas: CanvasTexture = lit as CanvasTexture
		if canvas != null:
			canvas.diffuse_texture = cut
		_stock.texture = canvas if canvas != null else cut
		_stock_of = art
	return _stock


## `art` with its corners cut at CORNERS, scaled from card size to the art's size.
static func cut_corners(art: Texture2D) -> Texture2D:
	if art == null:
		return art
	var scale: float = float(art.get_width()) / CARD.x
	var radii: Array[float] = []
	for radius: float in CORNERS:
		radii.append(radius * scale)
	return PaperCut.cut(art, radii)


## Texture of card stock solid at the top left corner and fading toward the art. Opacity is
## linear in a rounded-square distance from FADE_SOLID to FADE_GONE.
static func corner_fade() -> ImageTexture:
	if _fade != null:
		return _fade
	var image: Image = Image.create_empty(FADE_TEXELS, FADE_TEXELS, false, Image.FORMAT_RGBA8)
	for y: int in FADE_TEXELS:
		for x: int in FADE_TEXELS:
			var at: Vector2 = (Vector2(x, y) + Vector2.ONE * 0.5) / FADE_TEXELS
			var reach: float = pow(pow(at.x, FADE_ROUND) + pow(at.y, FADE_ROUND), 1.0 / FADE_ROUND)
			image.set_pixel(x, y, Color(ScreenKit.CARD_STOCK, fade_at(reach)))
	_fade = ImageTexture.create_from_image(image)
	return _fade


## Stock opacity at distance `reach` from the corner, as a share of the corner: 1 at the
## corner, FADE_START at FADE_SOLID, 0 from FADE_GONE on.
static func fade_at(reach: float) -> float:
	if reach <= FADE_SOLID:
		return lerpf(1.0, FADE_START, reach / FADE_SOLID)
	return FADE_START * clampf((FADE_GONE - reach) / (FADE_GONE - FADE_SOLID), 0.0, 1.0)
