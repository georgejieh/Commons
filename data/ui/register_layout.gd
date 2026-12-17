class_name RegisterLayout
extends Resource
## Layout and look of the desk the first-launch pages share: the household register open on the
## glass, the tray of name seals under it, the lot cup, the stamp, the folded notice and the
## open notice. Values marked as art pixels are in the cut picture's own pixels; everything else
## is in pixels of the 1920x1080 canvas, which the taller window extends with wood below.

@export_group("Register")
## Top of the register's box on the canvas.
@export var book_top: float = 158.0
## Least gap between the glass's upper and lower edges and the paint of the register and the
## tray.
@export var glass_clear: float = 16.0
## Column of the register's gutter, in art pixels; it stands on the glass's centre line.
@export var gutter: float = 463.5
## The left page's writing room, in art pixels, clear of the foxed edges and the gutter.
@export var left_page: Rect2 = Rect2(80.0, 38.0, 354.0, 458.0)
## The right page's writing room, in art pixels.
@export var right_page: Rect2 = Rect2(494.0, 38.0, 372.0, 458.0)
## Distance between two ruled lines.
@export var rule_pitch: float = 52.0
## Lines ruled on each page, counted from the top one.
@export var rules: int = 7
## Distance from the writing room's top to the first ruled line, under the page's head.
@export var head_room: float = 94.0
## Gap from each page's head's baseline to the top of the first line of words under it: the
## left page's, then the right page's.
@export var head_gap: Vector2 = Vector2(21.0, 28.0)
## Font size of the left page's head at the standard text size.
@export var head_size: int = 18
## Font size of the right page's head, in display type.
@export var title_size: int = 40
## Font size of a family's entry at the standard text size.
@export var entry_size: int = 24
## Font size of the name written on the line, in display type.
@export var name_size: int = 40
## Font size of the line under the name saying why it is refused, at the standard text size.
@export var note_size: int = 22
## Index of the right page's ruled line the name is written on.
@export var name_rule: int = 1
## Gap between the left page's two columns of families.
@export var column_gap: float = 26.0
## Families in each column on the left page.
@export var column_rows: int = 7
## Side of the small seal mark at the end of a family's entry.
@export var entry_mark: float = 22.0
## Side of the seal mark the stamp leaves at the end of the name's line.
@export var name_mark: float = 36.0
## Turn of the marks, in radians, alternating in sign from mark to mark.
@export var mark_tilt: float = 0.06
## Gap between the end of words and their seal mark.
@export var mark_gap: float = 6.0
## Wash laid on the paper under the line while it is lit.
@export var wash: Color = Color(0.85, 0.52, 0.1, 0.24)
## Width of the line's rule while it is lit, and of a refused family's underline.
@export var lit_rule: float = 3.0
## Height of the wash over the line, above and below the rule.
@export var wash_reach: Vector2 = Vector2(50.0, 10.0)
## Width over which the wash fades out at its edges.
@export var wash_feather: float = 10.0
## Width of the cross marked before a refused family's seal mark.
@export var cross_wide: float = 14.0

@export_group("Seal tray")
## Least gap between the register's painted foot and the tray's painted top.
@export var tray_gap: float = 20.0
## The compartments' floors in the tray's art pixels: left and right edge of each column.
@export var floors_x: Array[Vector2] = [
	Vector2(26, 148),
	Vector2(157, 266),
	Vector2(275, 383),
	Vector2(392, 501),
	Vector2(510, 619),
	Vector2(628, 736),
	Vector2(745, 854),
	Vector2(863, 984),
]
## The compartments' floors in the tray's art pixels: top and bottom edge of each row.
@export var floors_y: Array[Vector2] = [Vector2(21, 101), Vector2(110, 185), Vector2(193, 270)]
## Size a seal is drawn at, inside its compartment's floor.
@export var seal_size: Vector2 = Vector2(98.0, 66.0)
## How far a seal rises when hovered or focused, and when it is the one picked; never past its
## compartment's upper rail.
@export var seal_lift: Vector2 = Vector2(2.0, 4.0)
## Font size of a seal's name at the standard text size.
@export var seal_name_size: int = 24

@export_group("Things")
## The lot cup: centre column, its foot's row, and the height of its taller state.
@export var cup: Vector3 = Vector3(183.0, 620.0, 250.0)
## The row of the stamp's foot, as Play's stamp stands at the table.
@export var stamp_foot: float = 740.0
## Share of the lifted stamp's picture, from its top, that is the stamp; the rest is the pad.
@export var stamp_share: float = 0.58
## Seconds the stamp takes to reach the name's line, to rest on it, and to go back.
@export var carry_times: Vector3 = Vector3(0.38, 0.14, 0.34)
## How high the stamp's path arcs between its pad and the line.
@export var carry_arc: float = 70.0
## How much larger the stamp is drawn at the top of its arc, as a share of its size.
@export var carry_grow: float = 0.2
## The carried stamp's shadow at the top of its arc: how far under the stamp it falls, as a
## share of the arc's height, and how much of its strength it loses.
@export var carry_shadow: Vector2 = Vector2(0.35, 0.5)
## The stamp's block in the lifted stamp's picture: its left and right edges as shares of the
## picture's width.
@export var stamp_block: Vector2 = Vector2(0.25, 0.81)
## Turn of the stamp as it strikes, in radians, bringing its tilted block down flat.
@export var strike_turn: float = -0.08
## How far under the seal mark's lower edge the stamp's picture comes down, so its block covers
## the mark.
@export var strike_under: float = 5.0
## Least gap between the glass's right edge and anything lying on the wood beside it.
@export var wood_clear: float = 8.0
## The folded notice: centre column, its foot's row and its height.
@export var slip: Vector3 = Vector3(1731.0, 330.0, 118.0)
## Where the paperweight's centre sits on the folded notice, as shares of its picture.
@export var weight_on: Vector2 = Vector2(0.8, 0.22)
## The pencil in the register's gutter: the row of its centre and its length.
@export var pencil: Vector2 = Vector2(590.0, 200.0)

@export_group("Notice")
## The printed red border's inside, in the open notice's art pixels.
@export var notice_border: Rect2 = Rect2(66.0, 66.0, 860.0, 560.0)
## Margin kept between the border and the notice's words, on every side.
@export var notice_pad: float = 34.0
## Font size of the notice's three lines at the standard text size.
@export var notice_size: int = 26
## Gap between the notice's lines.
@export var notice_gap: float = 14.0

@export_group("Arrival")
## Width of Wang's slip where the tray stood.
@export var wang_width: float = 640.0
