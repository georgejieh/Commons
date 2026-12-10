class_name CardStock
extends RefCounted
## The card stock every card face on the table is printed on, made once and shared: the
## frame art with its four corners cut round (PaperCut), so no card shows the art's square
## ground outside its painted corner wherever it lies, in the hand, on the pile or anywhere
## else; and the picture card's corner fade from stock to art.

## The radius each corner is cut at, in the pixels of a card at full size (120 by 168):
## top left, top right, bottom right, bottom left. The Highlight edge's 12 less its 3 of
## expand, give or take the wear.
const CORNERS: Array[float] = [9.0, 8.0, 9.5, 8.5]
## A card's size at full scale, which the corners are measured against.
const CARD: Vector2 = Vector2(120, 168)
## How far in from the edge of the fade's corner it stays solid, as a share of it.
const FADE_SOLID: float = 0.4
## How far in the fade has gone to nothing, as a share of the corner: short of its right
## and bottom edges, so no edge of it shows over the art.
const FADE_GONE: float = 0.97
## The power of the fade's distance from its corner: above 2 the fade keeps squarer to
## the corner's sides, so the stock stays behind the whole rank and suit and still is gone
## by the corner's far edges and its far corner.
const FADE_ROUND: float = 4.0
## How strong the stock is where the fade starts, from 0 to 1.
const FADE_START: float = 0.92
## The side of the fade's texture, in pixels: near the smallest corner drawn, so no corner
## is drawn from it by skipping its pixels, which would show steps.
const FADE_TEXELS: int = 64

static var _stock: StyleBoxTexture = null
static var _stock_of: Texture2D = null
static var _fade: ImageTexture = null


## The lit card stock for the frame art, its corners cut round; made again only when the
## art is another.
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


## The art with its corners cut round at CORNERS, scaled from a card's size to the art's.
static func cut_corners(art: Texture2D) -> Texture2D:
	if art == null:
		return art
	var scale: float = float(art.get_width()) / CARD.x
	var radii: Array[float] = []
	for radius: float in CORNERS:
		radii.append(radius * scale)
	return PaperCut.cut(art, radii)


## Card stock that is solid in the top left corner and fades out toward the art: by a
## rounded square's distance from the corner, linear from FADE_SOLID to FADE_GONE, so it
## has gone to nothing before its texture's right and bottom edges and no line shows
## where its rect ends over the art.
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


## The stock's strength at a reach from the corner, as a share of the corner: whole at the
## corner, FADE_START at FADE_SOLID, nothing from FADE_GONE on.
static func fade_at(reach: float) -> float:
	if reach <= FADE_SOLID:
		return lerpf(1.0, FADE_START, reach / FADE_SOLID)
	return FADE_START * clampf((FADE_GONE - reach) / (FADE_GONE - FADE_SOLID), 0.0, 1.0)
