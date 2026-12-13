class_name TitlePage
extends Resource
## Layout and look of the title's painted poster: where things are on it, how the lettering is
## set on them, and how they respond to the hand. Painting values are in the painting's own
## pixels, the same at every corruption stage; type sizes are in pixels at Standard.

@export_group("Painting")
## Curve of the top of the red banner's cloth under its rope, down the painting:
## y = x.x * x^2 + x.y * x + x.z.
@export var banner_top: Vector3 = Vector3(-0.0003142, 0.478702, 48.3212)
## The same curve for the cloth's foot, over its gold band.
@export var banner_foot: Vector3 = Vector3(-0.000454, 0.620888, 232.0355)
## Horizontal extent of the banner's calm cloth: from clear of its left folds to clear of its
## right.
@export var banner_span: Vector2 = Vector2(300.0, 1036.0)
## Outline of the cream cloth, with the ink around it, clockwise from its upper left corner.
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
## Centre of the cloth's calm area, where its lettering sits.
@export var cloth_middle: Vector2 = Vector2(736.0, 598.0)
## Centre of the signpost's flat top.
@export var post_top: Vector2 = Vector2(1269.0, 430.0)
## Where the road runs out of sight toward the village: the way out of the page.
@export var way_out: Vector2 = Vector2(1118.0, 792.0)
## Faces nearest the page's controls, which no control may cover: the young man with the pole,
## the woman in the headscarf, the man holding the cloth, the man with the other pole, and the
## man at the left edge.
@export var faces: Array[Rect2] = [
	Rect2(50, 565, 190, 190),
	Rect2(385, 690, 150, 180),
	Rect2(808, 706, 90, 92),
	Rect2(982, 734, 66, 62),
	Rect2(10, 726, 68, 100),
]

@export_group("Demo sticker")
## Box the demo's sticker is drawn in (`DemoSticker`), down the painting. Its round sheet covers
## the sun's disc. The cutting tool (`tools/title_parts.json`) uses the same box.
@export var sticker_box: Rect2 = Rect2(1223, 50, 250, 250)
## Distance from its middle that its flat printed field reaches before the pale border, as a
## fraction of half its box.
@export var sticker_field: float = 0.84
## The side it lifts and tears from at every stage: direction from its middle (x, y), and how
## far that way its field lies flat and whole, as a fraction of half its box (z).
@export var sticker_torn: Vector3 = Vector3(0.889, -0.459, 0.66)
## Angle in degrees by which it is stuck off level, its right end higher.
@export var sticker_lean: float = -5.0
## Font sizes of its heading (x) and its line (y) at Standard.
@export var sticker_sizes: Vector2i = Vector2i(26, 21)
## Longest a row of its heading (x) and of its line (y) may run before breaking, in ems, so
## rows break at the same words at every size.
@export var sticker_measure: Vector2 = Vector2(7.0, 9.6)
## Line spacing as a fraction of the type size: in its heading (x) and in its line (y); and the
## space from its heading to its line as a fraction of the line's size (z).
@export var sticker_leading: Vector3 = Vector3(1.1, 1.15, 1.3)
## Ink colour of its type: the pale cream of its border.
@export var sticker_ink: Color = Color(0.94, 0.894, 0.784)
## Hard shadow under it: offset down the painting (x, y) and darkness (z).
@export var sticker_shadow: Vector3 = Vector3(3.0, 4.0, 0.45)

@export_group("Lettering")
## Box of the painting that the game's name picture lies on. The name is lettered art, brushed
## on the banner in gold and laid over it (`RoomParts.NAME`). The cutting tool
## (`tools/title_parts.json`) uses the same box.
@export var name_box: Rect2 = Rect2(290, 149, 756, 295)
## Where each of the name's letters begins across its picture, and where the last ends, as
## fractions of the picture's width. These are the boxes the name is pressed through, one per
## letter, cut in the gaps between letters.
@export var name_letters: PackedFloat32Array = [
	0.0952, 0.2368, 0.336, 0.4735, 0.6111, 0.7077, 0.8042, 0.9048
]
## Curve of the line the name's feet stand on, down the painting (`Sag`). Paint running from
## them at later stages hangs slightly below it.
@export var name_foot: Vector3 = Vector3(-0.0002078, 0.315598, 272.22)
## How the ink of the cloth's lettering is drawn while the cloth is lit: the fraction of its own
## lightness it is darkened to (x), and how much of a second coat is laid (y). Ink with light
## behind the cloth looks darker on it; the amount is small enough that the brush's dry patches
## still show. The cloth's words are art, so they keep their size.
@export var cloth_lit_ink: Vector2 = Vector2(0.65, 0.5)
## Colour the lit cloth's picture is drawn in while the cloth is held down: the warm brown of
## the cloth's own shadowed folds, dark enough to sit below the cloth at rest, with its glow
## still around it. A plain grey this dark turned the cream cloth grey-green, off the poster's
## inks.
@export var cloth_press: Color = Color(0.82, 0.67, 0.5)
## Where hands hold the cloth: the fist at each upper corner, and the hand on its foot. The
## lettering stays clear of them.
@export
var cloth_held: PackedVector2Array = [Vector2(452, 515), Vector2(1012, 532), Vector2(666, 672)]

@export_group("Signpost")
## Height of a board on the post.
@export var plank_height: float = 52.0
## Gap between two boards: room for a board's point to lift under the hand without reaching the
## board above, and for most of a lit board's glow.
@export var plank_gap: float = 12.0
## How far under the post's top the first board hangs.
@export var plank_drop: float = 16.0
## Least width of a board, so a short word still has a fingerpost.
@export var plank_width: float = 236.0
## Distance of a board's nails along it, as a multiple of its height: where the post stands
## behind it.
@export var plank_nail: float = 1.05
## Each plank's clear wood, in its painting's pixels, in the order of `RoomParts.PLANKS`: across,
## from the right of its nails to where its point begins, and down, the rows its wood fills.
## Measured as the mean over the stages, since each plank is sawn slightly differently. A
## board's words sit on its middle.
@export var plank_wood: Array[Rect2] = [
	Rect2(107.0, 2.0, 526.0, 94.0),
	Rect2(108.5, 2.0, 525.0, 89.5),
	Rect2(106.5, 3.0, 527.5, 88.0),
	Rect2(108.5, 2.5, 525.5, 89.5),
	Rect2(108.0, 3.0, 526.5, 88.0),
]
## Font size of a board's words at Standard: a step above the buttons, since words in wood are
## read from further off.
@export var plank_text: int = 26
## Colour of the boards' words, which are cut into the wood: their own colour through the middle
## of a stroke, the floor of the cut. Nearly solid, so they contrast with the wood by 7:1 or
## more at every stage.
@export var words_ink: Color = Color(0.078, 0.055, 0.035, 0.975)
## Colour of a cut's wall in shadow: a lip on the upper left of every stroke.
@export var carve_shadow: Color = Color(0.031, 0.016, 0.004, 0.95)
## Colour of the light a cut's far wall catches: a lip on the lower right of every stroke.
@export var carve_catch: Color = Color(1.0, 0.925, 0.745, 0.85)
## Depth of a cut as a fraction of the type size, at stage 0 (x) and at the last stage (y). It is
## cut deeper as the page worsens so the words stay as dark.
@export var carve_deep: Vector2 = Vector2(0.055, 0.075)
## Clear wood before a board's words and after them, in screen pixels: the least the longest
## words have, between the nails and where the point begins.
@export var plank_inset: Vector2 = Vector2(18.0, 36.0)
## Least clear screen to the right of the boards' points.
@export var plank_margin: float = 32.0

@export_group("File card")
## How far under the post's top the file card's foot is tucked, in painting pixels. The card
## stands on the post's top with its foot behind the first board; this is deep enough that the
## whole foot stays behind the board as the card leans (at 22 its higher end showed past the
## board's edge).
@export var card_tuck: float = 38.0
## How far left of the post's middle the card's left edge is, in painting pixels.
@export var card_left: float = 34.0
## Lean of the card in degrees; its right end is higher.
@export var card_lean: float = 3.0
## Font size of the card's words at Standard: the boards' size.
@export var card_size: int = 24
## Where the card's file-name line sits on its art, as fractions of it: across the card over its
## seal.
@export var card_name: Rect2 = Rect2(0.07, 0.15, 0.86, 0.3)
## Where the card's count line sits on its art, as fractions of it: beside the seal.
@export var card_count: Rect2 = Rect2(0.07, 0.5, 0.62, 0.3)
## Painting row just under the sun's disc (later the eye). What stands at the post's top stays
## under it; a larger text size grows the card only as far as that.
@export var sun_foot: float = 306.0

@export_group("Notices")
## Width of a notice's sheet, in screen pixels: a column of about 45 letters.
@export var notice_width: float = 600.0
## How dark the page goes under a notice. Less than under the game's other notices, so the name
## stays the most prominent thing on the page.
@export var notice_dim: float = 0.6

@export_group("Answers")
## How far a board turns on its nails toward the hand, in degrees. Its point lifts and stops
## short of the board above, however long the text size has made the boards.
@export var plank_swing: float = 1.1
## Colour a lit board glows with (`RoomGlow`): sun colour, paler than the store lamp's gold,
## which would be lost against this page's rays and wheat.
@export var glow_color: Color = Color("fff4d2")
## How far a board's glow reaches, as a multiple of the room's; less, since another board is
## close by.
@export var plank_glow: float = 0.8
## Lift over its own lightness at which the lit cloth's picture is drawn. The cloth has no glow
## around it, so the light in it shows it is lit.
@export var cloth_lift: float = 1.1
## Least lightness of the cloth's own paint, read from the painting (`ClothSilhouette`); a pixel
## below it is the ink around the cloth, a hand's shade or the banner behind. The lit picture is
## cut to the silhouette.
@export var cloth_lightness: float = 0.6
## How far, in painting pixels, the silhouette is grown over that ink and only that ink.
@export var cloth_ink_width: int = 3
