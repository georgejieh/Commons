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
## Where the cloth is held and cannot move: the fist at each upper corner, and the hand on
## its foot.
@export
var cloth_held: PackedVector2Array = [Vector2(452, 515), Vector2(1012, 532), Vector2(666, 672)]
## The middle of the cloth's calm, where its words stand.
@export var cloth_middle: Vector2 = Vector2(736.0, 598.0)
## How far the cloth leans, in degrees: its right end hangs lower.
@export var cloth_lean: float = 2.3
## The signpost: the middle of its flat top.
@export var post_top: Vector2 = Vector2(1269.0, 430.0)
## The middle of the family's file stamp: at the right edge under the sun, over its rays
## and above the first board, so it lies on neither the sun nor, later, the eye.
@export var stamp_middle: Vector2 = Vector2(1550.0, 348.0)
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
## The cloth's words: display type.
@export var cloth_size: int = 64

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

@export_group("Answers")
## How far the cloth's top and foot swell toward the hand where nothing holds them, in the
## painting's pixels: more than this smears the sky the cloth's edge is cut with.
@export var swell: float = 7.0
## How near a holding hand the cloth does not move at all, and how far from one it moves
## freely.
@export var swell_reach: Vector2 = Vector2(40.0, 190.0)
## How far a board turns on its nails toward the hand, in degrees: its point lifts, and
## stops short of the board over it.
@export var plank_swing: float = 1.5
## The light a lit thing glows with (RoomGlow): the sun's on a poster, paler than the gold
## of the store's lamp, which is lost on this page's rays and wheat.
@export var glow_color: Color = Color("fff4d2")
## The cloth's glow: how far it reaches, as a multiple of the room's, and how strong it is,
## as a share of the room's. Further, since the cloth is the largest thing on the page, and
## fainter, since at the room's strength so wide a glow reads as a white band.
@export var cloth_glow: Vector2 = Vector2(1.5, 0.6)
## How far a board's glow reaches, as a multiple of the room's: less, since another board
## is close by.
@export var plank_glow: float = 0.8
## How near a holding hand the cloth's glow is out, and how far from one it is whole, in
## the painting's pixels: no light lies over a fist.
@export var glow_hand: Vector2 = Vector2(36.0, 140.0)
## Where an arm lies along the cloth's edge without holding it: the glow is out there too.
@export var cloth_arms: PackedVector2Array = [Vector2(454, 610)]
