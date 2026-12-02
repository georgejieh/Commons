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
## The middle of the cloth's calm, where its lettering stands.
@export var cloth_middle: Vector2 = Vector2(736.0, 598.0)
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

@export_group("Demo bill")
## Where the demo's handbill is pasted (DemoBill): its top left corner, down the
## painting, in the sky over the banner's left end, left of where the hands reach in at
## the last stage.
@export var bill_at: Vector2 = Vector2(262, 14)
## How far off level it is pasted, in degrees: its right end lower, as the cord under it
## falls.
@export var bill_lean: float = 2.0
## The sizes of its heading (x) and its line (y), at Standard.
@export var bill_sizes: Vector2i = Vector2i(24, 18)
## How far over the banner's cloth its cord stands, down the painting: the bill keeps
## above it.
@export var cord_rise: float = 26.0

@export_group("Lettering")
## The game's name is lettered art, brushed on the banner in gold and laid over it
## (RoomParts.NAME): the box of the painting its picture lies on. The tool that cuts it
## (tools/title_parts.json) has the same box.
@export var name_box: Rect2 = Rect2(290, 149, 756, 295)
## Where each of the name's letters begins across its picture, and where the last ends, as
## shares of the picture's width: the boxes the name is pressed through, one a letter,
## cut in the gaps between its letters.
@export var name_letters: PackedFloat32Array = [
	0.0952, 0.2368, 0.336, 0.4735, 0.6111, 0.7077, 0.8042, 0.9048
]
## The line the name's feet stand on, down the painting (Sag): the paint that runs from
## them at later stages hangs a little under it.
@export var name_foot: Vector3 = Vector3(-0.0002078, 0.315598, 272.22)
## The cloth's words are lettered art, brushed on the cloth by the poster's own hand and
## laid over it in every state (RoomParts.CLOTH_WORDS): they hold their size as art does.
## While the cloth is lit, how its lettering's ink is drawn: the share of its own
## lightness it is darkened to, and how much of a second coat of it is laid: ink with
## light behind its cloth stands darker on it. Little enough that the brush's dry patches
## still show.
@export var cloth_lit_ink: Vector2 = Vector2(0.75, 0.5)
## What the lit cloth's picture is drawn in while the cloth is held down: the warm brown
## of the cloth's own folds in shadow, dark enough to stand under the cloth at rest, as
## a pressed board stands under a board at rest, with its glow still round it. A plain
## grey as dark turned the cream cloth grey-green, off the poster's inks.
@export var cloth_press: Color = Color(0.82, 0.67, 0.5)
## Where hands hold the cloth: the fist at each upper corner, and the hand on its foot.
## The lettering keeps clear of them, and the cloth's glow is out at them.
@export
var cloth_held: PackedVector2Array = [Vector2(452, 515), Vector2(1012, 532), Vector2(666, 672)]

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
## The size of a board's words, at Standard: a step over the game's buttons, since words
## in wood are read from further off.
@export var plank_text: int = 26
## Which way the boards' words are in the wood: cut into it (true), or burned into it.
@export var words_carved: bool = true
## The words' own colour through the middle of a stroke, the floor of a cut or the char
## of a burn: nearly solid, so they stand off the wood by 7 to 1 or more at every stage.
@export var words_ink: Color = Color(0.078, 0.055, 0.035, 0.975)
## A cut's wall in shadow, a lip on the upper left of every stroke.
@export var carve_shadow: Color = Color(0.031, 0.016, 0.004, 0.95)
## The light a cut's far wall catches, a lip on the lower right of every stroke.
@export var carve_catch: Color = Color(1.0, 0.925, 0.745, 0.85)
## How deep a cut is, as a share of the type's size, at stage 0 (x) and at the last
## stage (y): it is cut deeper as the page worsens, and its words stay as dark.
@export var carve_deep: Vector2 = Vector2(0.055, 0.075)
## The singe round a burned stroke.
@export var burn_singe: Color = Color(0.25, 0.12, 0.035, 0.5)
## How far the singe spreads from a stroke, as a share of the type's size, at stage 0
## and at the last stage.
@export var burn_spread: Vector2 = Vector2(0.045, 0.065)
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
@export var plank_swing: float = 1.1
## The light a lit board glows with (RoomGlow): the sun's on a poster, paler than the gold
## of the store's lamp, which is lost on this page's rays and wheat.
@export var glow_color: Color = Color("fff4d2")
## How far a board's glow reaches, as a multiple of the room's: less, since another board
## is close by.
@export var plank_glow: float = 0.8
## How far the cloth's glow reaches, as a multiple of the room's: further, since the
## cloth is the largest thing on the page.
@export var cloth_glow: float = 1.5
## How near a holding hand the cloth's glow is out, and how far from one it is whole, in
## the painting's pixels: no light lies over a fist.
@export var glow_hand: Vector2 = Vector2(36.0, 140.0)
