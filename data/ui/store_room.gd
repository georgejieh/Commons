class_name StoreRoom
extends Resource
## Layout, look and animation of the store's painted room. Values for the painting are in the
## painting's own pixels, as `tools/cut_store_parts.py` crops it; everything else is in pixels of
## the 1920 px canvas.

@export_group("Painting")
## Least height of the painting, from its top, that the mural takes; it never stretches.
@export var mural_foot: float = 278.0
## Where the plain wall ends over the wainscot; nothing stretches from here down.
@export var wall_foot: float = 616.0
## The counter's far edge, where its top meets the wainscot.
@export var counter_back: float = 792.0
## The counter's near edge, over its front.
@export var counter_front: float = 856.0
## The doorway: its frame's outer left, the painting's right edge, its head and its sill.
@export var doorway: Rect2 = Rect2(1484.0, 238.0, 148.0, 545.0)

@export_group("Layout")
## Least margin at the left and right.
@export var side: float = 30.0
## Distance that wall hangings keep from the doorway's frame.
@export var door_gap: float = 6.0
## Distance up from the counter's near edge at which props on the counter stand.
@export var counter_foot: float = 4.0
## Gap over the sign, the booklet and the rail, whatever the page holds.
@export var top_gap: float = 14.0
## Gap under the sign and the rail: least, most.
@export var header_gap: Vector2 = Vector2(6.0, 16.0)
## Gap between the cubbyholes and the board's top: least, most.
@export var shelf_gap: Vector2 = Vector2(4.0, 16.0)
## Spacing between the pieces of the heading row.
@export var header_split: float = 26.0
## Height of a prop in a cubbyhole: the least it is drawn down to, and the tallest it reaches.
@export var prop_height: Vector2 = Vector2(48.0, 80.0)
## Height at which a prop standing on the shelf itself is drawn.
@export var shelf_thing: float = 70.0
## Height of the shelf's cubbyholes: the height they take before the gaps shrink, and the
## tallest they grow to when there is room.
@export var shelf_height: Vector2 = Vector2(95.0, 120.0)
## Inset inside a cubbyhole, left, top, right and bottom, to clear its boards.
@export var cubby_inset: Vector4 = Vector4(9.0, 14.0, 9.0, 12.0)
## Distance in from the cubbyhole sprite's left and right edges that its posts' lit faces reach,
## in sprite pixels. A prop and its label may stand over a post's shaded inner side.
@export var post_face: Vector2 = Vector2(15.0, 15.0)
## Least room inside a cubbyhole between its posts' lit faces and the prop and label between
## them.
@export var post_clear: float = 4.0
## Inset inside the cubbyhole that holds the deck's cards, left, top, right and bottom: 8 px of
## air under its top board and inside its right post, and its middle as far under the
## cubbyholes' middle as the labels' (`cubby_inset`), so its tags and the labels share a line.
@export var rack_inset: Vector4 = Vector4(17.0, 22.0, 17.0, 20.0)
## Gap between a prop in a cubbyhole and its label.
@export var label_gap: float = 4.0
## Inset inside a label, left, top, right and bottom.
@export var label_inset: Vector4 = Vector4(21.0, 6.0, 21.0, 6.0)
## A price tag's green face, as fractions of the tag's drawn height: from its left end to the
## eyelet's right edge (x), and in from its right end (y). A tag's words are centred on the face
## at every height.
@export var tag_face: Vector2 = Vector2(0.53, 0.14)
## Inset inside a large price tag, on a stall's card or a Directive: room beyond the face's
## edges at left and right, and above and below the words. There is more below than above
## because the face's line holds more under its letters.
@export var tag_inset: Vector4 = Vector4(14.0, 7.0, 14.0, 11.0)
## Inset inside a small price tag, on the counter or on the shelf's deck cards; as `tag_inset`.
@export var small_tag_inset: Vector4 = Vector4(11.0, 2.0, 11.0, 2.0)
## Inset, across and down, inside a scrap of paper that a heading is lettered on.
@export var scrap_inset: Vector2 = Vector2(10.0, 0.0)
## Inset inside the sign's frame, left, top, right and bottom.
@export var sign_inset: Vector4 = Vector4(44.0, 26.0, 44.0, 28.0)
## Empty space in the big name's line over its letters and under them, which the sign's
## lettering leaves out.
@export var sign_trim: Vector2i = Vector2i(18, 14)
## The same trim for the Resentment count on its slip.
@export var count_trim: Vector2i = Vector2i(11, 5)
## Inset inside a frame, on all sides.
@export var frame_inset: float = 24.0
## Gap between a print's words and its frame's inner edge at each side, beyond the frame's
## inset.
@export var print_clear: float = 10.0
## Inset inside a clipboard's board, left, top, right and bottom.
@export var clipboard_inset: Vector4 = Vector4(26.0, 21.0, 26.0, 22.0)
## Height of a clipboard's clip.
@export var board_clip: float = 38.0
## How high a clipboard's clip stands over its board; also the least gap between two boards.
@export var clip_rise: float = 24.0
## Inset inside the cork board's frame, on all sides.
@export var board_inset: float = 17.0
## Where the cork board's painted frame ends, inside the board's box: left, top, right and
## bottom, in pixels. The wood is 15 px at the left and top; at the right and foot a dark groove
## inside the wood reads as the frame's edge, 19 px in (rows 236 and 378 of the atlas board's
## 399 by 257, less its 2 px of bleed).
@export var board_frame: Vector4 = Vector4(15.0, 15.0, 19.0, 19.0)
## The booklet cover's green face inside the booklet's box, in pixels: left (right of its
## rings), top, right and bottom (over its page curl and its leaves' edges). Each lies in the
## part's unstretched slice, so it holds at every size.
@export var booklet_face: Vector4 = Vector4(32.0, 6.0, 11.0, 16.0)
## Margin on every side between the booklet's face and the label on it.
@export var booklet_margin: float = 10.0
## How far the slip of true figures is tucked up over the booklet's foot, so that at Largest it
## ends over the frames on the shelf.
@export var books_tuck: float = 20.0
## Inset, across and down, inside the calm patch on the booklet's cover.
@export var patch_inset: Vector2 = Vector2(12.0, 2.0)
## Inset, across and down, inside the notice on the door.
@export var notice_inset: Vector2 = Vector2(18.0, 20.0)
## How much lower the notice's words sit than the middle of its paper, so they are centred in
## what its printed band leaves.
@export var notice_band: float = 4.0
## Fraction of the doorway, from its head, that takes the press; its foot is behind whatever
## stands at the counter's end.
@export var door_reach: float = 0.8
## How far down the door its notice hangs, as a fraction of the doorway.
@export var notice_at: float = 0.42
## Fraction of its painted width at which a half-open door is drawn; the rest is turned away.
@export var half_open_wide: float = 0.68
## Height of a clip on the rail.
@export var clip_height: float = 26.0
## How far under the rail's top its slips hang.
@export var slip_drop: float = 18.0
## Height of the rail.
@export var rail_height: float = 34.0
## Gap by which the head row's rails and their hangings stop short of the tutorial's Skip.
@export var skip_clear: float = 18.0
## Width of a drawing pin on the board.
@export var pin_width: float = 19.0
## Width of the head of the nail the booklet hangs on.
@export var nail_width: float = 27.0

@export_group("Light and shade")
## Paper colour of everything drawn in code in the room, matching the painted papers: the shelf
## label's ground at stage 0.
@export var paper_clean: Color = Color("fdd18d")
## The same colour at the most wear: the decayed label's ground.
@export var paper_worn: Color = Color("e0ae66")
## Colour laid over the wall where a print hung, clean.
@export var bare_wall: Color = Color(1.0, 0.72, 0.55, 0.2)
## The same at the most wear.
@export var bare_wall_worn: Color = Color(0.8, 0.5, 0.38, 0.14)
## How far the paler wall where a print hung fades out at its edge, in pixels.
@export var bare_feather: float = 10.0
## Colour of a shadow in the room.
@export var shadow: Color = Color(0.07, 0.03, 0.02, 0.5)
## How far down a hanging prop's shadow falls, and how much further as it tips.
@export var hang_drop: Vector2 = Vector2(9.0, 7.0)
## Softness of a hanging prop's shadow, and how much softer as it tips.
@export var hang_soft: Vector2 = Vector2(10.0, 6.0)
## Softness of the shadow a standing prop casts at its foot.
@export var stand_soft: float = 8.0
## Colour every piece on the page is multiplied by after dark, in the black market.
@export var night: Color = Color(0.82, 0.8, 0.92)
## Colour of the light from the door when clean.
@export var daylight: Color = Color(1.0, 0.9, 0.66)
## The same light once the village has spoiled, at the most wear.
@export var spoiled_light: Color = Color(0.86, 0.36, 0.16)
## The dark behind the curtain.
@export var curtain_dark: Color = Color(0.04, 0.02, 0.05)
## Strength of the light on the floor with the door half open (x) and wide open (y).
@export var floor_light: Vector2 = Vector2(0.14, 0.42)

@export_group("Answers")
## Scale a frame tips to toward the hand, as a multiple of its size.
@export var tip_scale: float = 1.02
## Seconds it takes to tip.
@export var tip_time: float = 0.16
## How far a clipboard swings on its nail, in degrees.
@export var swing: float = 1.6
## How far a price tag swings on its string, in degrees.
@export var tag_swing: float = 2.2
## Seconds a swing takes to settle.
@export var swing_time: float = 0.7
## Seconds a curtain, lid, seal or the door takes to open.
@export var open_time: float = 0.16
## How far a prop gives as it changes, as a fraction of its height.
@export var give: float = 0.08
## Colour of the glow behind whatever the hand is on or has focus: a light gold at least 3:1
## lighter than the wall and the shelf, so it reads in grayscale too.
@export var glow_color: Color = Color("f2d27a")
## Colour of the tutorial's light around a prop on cream paper, where the gold above matches the
## paper and would not show: a deeper amber, darker than the paper, so it reads in grayscale too.
@export var glow_paper_color: Color = Color("c8800f")
## How far the glow reaches past the prop's shape, in pixels. At 10 px, with ring strengths 0.5,
## 0.26 and 0.12, readers took over a second to find the seat whose turn it was and the prop in
## focus.
@export var glow_reach: float = 14.0
## Strength of each ring of the glow, nearest first; each ring is a copy of the shape drawn that
## far out.
@export var glow_rings: PackedFloat32Array = PackedFloat32Array([0.62, 0.36, 0.18])
## Unevenness of the glow around the prop, clean and at the most wear: grime on the light.
@export var glow_patchy: Vector2 = Vector2(0.12, 0.45)
## While the tutorial points at a prop, its glow is drawn a second time this many times further
## out, so it stands out at a glance among unlit props.
@export var glow_call_reach: float = 1.8
## Seconds one breath of the called glow takes.
@export var glow_call_breath: float = 1.5
## Fraction of its strength the called glow keeps at the low point of a breath.
@export var glow_call_low: float = 0.55
## Seconds the page takes to leave through the door or the curtain.
@export var leave_time: float = 0.45
## Scale the page is pushed to on the way out, as a multiple of its size.
@export var leave_scale: float = 1.5
## Seconds a torn coupon takes to fall.
@export var leaf_time: float = 0.8
## How far a torn coupon falls, across and down.
@export var leaf_fall: Vector2 = Vector2(34.0, 150.0)
## Size of a torn coupon.
@export var leaf_size: Vector2 = Vector2(58.0, 26.0)
## How far a torn coupon turns as it falls, in degrees.
@export var leaf_turn: float = 38.0
