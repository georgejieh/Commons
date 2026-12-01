class_name TitlePage
extends Resource
## Where things are on the title's painted poster (ADR 0044), how its lettering is set on
## them and how they answer the hand. What lies on the painting is in the painting's own
## pixels, the same at every corruption stage; a size of type is in pixels at Standard.

@export_group("Painting")
## The red banner's cloth under its rope, down the painting: y = x.x * x² + x.y * x + x.z.
@export var banner_top: Vector3 = Vector3(-0.0003142, 0.478702, 48.3212)
## The same of the cloth's foot, over its gold band.
@export var banner_foot: Vector3 = Vector3(-0.000454, 0.620888, 232.0355)
## The banner's calm cloth, across: from clear of its left folds to clear of its right.
@export var banner_span: Vector2 = Vector2(300.0, 1036.0)
## The cream cloth's outline with the ink round it, clockwise from its upper left corner.
@export var cloth: PackedVector2Array = [
	Vector2(456, 491),
	Vector2(480, 496),
	Vector2(500, 499),
	Vector2(560, 509),
	Vector2(620, 518),
	Vector2(660, 523),
	Vector2(700, 525),
	Vector2(740, 527),
	Vector2(820, 527),
	Vector2(880, 526),
	Vector2(940, 523),
	Vector2(980, 520),
	Vector2(1004, 516),
	Vector2(1010, 524),
	Vector2(1007, 540),
	Vector2(996, 572),
	Vector2(984, 602),
	Vector2(964, 633),
	Vector2(943, 658),
	Vector2(922, 674),
	Vector2(905, 679),
	Vector2(880, 672),
	Vector2(860, 668),
	Vector2(840, 669),
	Vector2(820, 671),
	Vector2(780, 674),
	Vector2(740, 676),
	Vector2(700, 676),
	Vector2(672, 676),
	Vector2(640, 669),
	Vector2(600, 666),
	Vector2(560, 664),
	Vector2(520, 662),
	Vector2(490, 660),
	Vector2(453, 663),
	Vector2(455, 600),
	Vector2(456, 545),
]
## The middle of the cloth's calm, where its words stand.
@export var cloth_middle: Vector2 = Vector2(736.0, 598.0)
## The line the cloth's own type hangs on, down the painting (Sag): through the middle
## of its calm, falling from left to right and sagging as the cloth does.
@export var cloth_line: Vector3 = Vector3(-0.000555, 0.841, 283.2)
## The signpost: the middle of its flat top.
@export var post_top: Vector2 = Vector2(1269.0, 430.0)
## Where the road runs out of sight toward the village: the way out of the page.
@export var way_out: Vector2 = Vector2(1118.0, 792.0)
## The faces nearest the page's controls, which no control may lie on: the young man with
## the pole, the woman in the headscarf, the man who holds the cloth, the man with the
## other pole and the man at the left edge.
@export var faces: Array[Rect2] = [
	Rect2(50, 565, 190, 190),
	Rect2(385, 690, 150, 180),
	Rect2(808, 706, 90, 92),
	Rect2(982, 734, 66, 62),
	Rect2(10, 726, 68, 100),
]

@export_group("Lettering")
## The game's name on the banner: display type, which holds its size (ADR 0034).
@export var name_size: int = 144
## The line under the name.
@export var line_size: int = 30
## Between the name's ink and the line under it. At 16 px two readers of the cloud frames
## of 2026-11-30 saw the line touch the name at Large and Largest: both are heavy type
## edged in ink, and the line climbs beside the name's first letter as the cloth sags.
@export var line_gap: float = 26.0
## The least clear cloth over the banner's lettering and under it, at Standard.
@export var banner_clear: float = 12.0
## How far over the middle of the cloth the lettering stands: the name is mostly small
## letters, whose heads stand well under a capital's, and a line of type wants more room
## under its feet, where its tails hang, than over its head.
@export var banner_rise: float = 10.0
## The cloth's words, when they are the game's own type: display type.
@export var cloth_size: int = 64
## How the cloth's words are made: lettered art, brushed on the cloth by the poster's own
## hand and laid over it in every state (RoomParts.CLOTH_WORDS), or the game's own type
## set into the cloth (ClothType).
@export var cloth_lettered: bool = true
## While the cloth is lit, how its lettering's ink is drawn: the share of its own
## lightness it is darkened to, and how much of a second coat of it is laid. As little as
## holds the words on the darker of the two lit pictures, the rays, at every stage, so
## the brush's dry patches still show.
@export var cloth_lit_ink: Vector2 = Vector2(0.75, 0.5)
## Where hands hold the cloth: the fist at each upper corner, and the hand on its foot.
## The lettering keeps clear of them.
@export
var cloth_held: PackedVector2Array = [Vector2(452, 515), Vector2(1012, 532), Vector2(666, 672)]
## The type's ink, a soot brown, and in its alpha how much of it lies on the cloth at the
## most, so the cloth shows through.
@export var cloth_ink: Color = Color(0.165, 0.102, 0.071, 0.9)
## How dry the type's brush ran, from 0 to 1: at the first stage, and at the last.
@export var cloth_dry: Vector2 = Vector2(0.3, 0.75)

@export_group("Signpost")
## How tall a board on the post is.
@export var plank_height: float = 52.0
## Between two boards: room for a board's point to lift under the hand without reaching
## the board over it, and for most of a lit board's glow.
@export var plank_gap: float = 12.0
## How far under the post's top the first board hangs.
@export var plank_drop: float = 16.0
## The least width of a board, so a short word still has a fingerpost.
@export var plank_width: float = 236.0
## A board's sprite: how far along it its nails are, how far its lettering starts and how
## long its point is, as multiples of its height.
@export var plank_nail: float = 1.05
@export var plank_blunt: float = 1.25
@export var plank_point: float = 0.76
## How far over a board's middle its words stand, as a multiple of its height, so their
## capitals are in the middle of the wood.
@export var plank_rise: float = 0.06
## Clear wood before a board's words and after them, in pixels of the screen: the least
## the longest words have, between the nails and where the point begins.
@export var plank_inset: Vector2 = Vector2(18.0, 36.0)
## The least clear screen right of the boards' points.
@export var plank_margin: float = 32.0

@export_group("File card")
## The household's file card stands on the post's top, its foot tucked behind the first
## board: how far under the post's top its foot is, and how far left of the post's middle
## its left edge, in the painting's pixels. Deep enough that the whole foot is behind the
## board as the card leans: at 22 its higher end stood a hair over the board's edge.
@export var card_tuck: float = 38.0
@export var card_left: float = 34.0
## How far the card leans, in degrees: its right end is the higher.
@export var card_lean: float = 3.0
## The card's words at Standard: the boards' own size, typed.
@export var card_size: int = 24
## Where the card's two lines stand on its art, as shares of it: the file's name across
## the card over its seal, and the count beside the seal.
@export var card_name: Rect2 = Rect2(0.07, 0.15, 0.86, 0.3)
@export var card_count: Rect2 = Rect2(0.07, 0.5, 0.62, 0.3)
## The painting's row just under the sun's disc, and later the eye: what stands at the
## post's top keeps under it. A larger text size grows the card only as far as that.
@export var sun_foot: float = 306.0

@export_group("Notices")
## How wide a notice's sheet is, in pixels of the screen: a column of about 45 letters.
@export var notice_width: float = 600.0
## How dark the page goes under a notice: less than under the game's other notices, so
## the name stays the loudest thing on the page.
@export var notice_dim: float = 0.6

@export_group("Answers")
## How far a board turns on its nails toward the hand, in degrees: its point lifts, and
## stops short of the board over it, however long the text size has made the boards.
@export var plank_swing: float = 1.3
## Which picture the lit cloth shows: the sun's disc glowing through it
## (RoomParts.CLOTH_GLOW), or its rays fanning from a disc (RoomParts.CLOTH_LIT).
@export var cloth_glows: bool = true
## The light a lit board glows with (RoomGlow): the sun's on a poster, paler than the gold
## of the store's lamp, which is lost on this page's rays and wheat.
@export var glow_color: Color = Color("fff4d2")
## How far a board's glow reaches, as a multiple of the room's: less, since another board
## is close by.
@export var plank_glow: float = 0.8
