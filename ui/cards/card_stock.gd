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
const FADE_SOLID: float = 0.45

static var _stock: StyleBoxTexture = null
static var _stock_of: Texture2D = null
static var _fade: GradientTexture2D = null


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


## Card stock that is solid in the top left corner and fades out toward the art.
static func corner_fade() -> GradientTexture2D:
	if _fade != null:
		return _fade
	var fade: Gradient = Gradient.new()
	fade.set_color(0, ScreenKit.CARD_STOCK)
	fade.set_color(1, Color(ScreenKit.CARD_STOCK, 0.0))
	fade.add_point(FADE_SOLID, Color(ScreenKit.CARD_STOCK, 0.92))
	var corner: GradientTexture2D = GradientTexture2D.new()
	corner.gradient = fade
	corner.fill = GradientTexture2D.FILL_RADIAL
	corner.fill_from = Vector2.ZERO
	corner.fill_to = Vector2(1.0, 1.0)
	corner.width = 64
	corner.height = 64
	_fade = corner
	return corner
