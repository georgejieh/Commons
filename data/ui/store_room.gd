class_name StoreRoom
extends Resource
## Where things are in the store's painted room (ADR 0044), how they stand in it and how
## they answer the hand. What lies on the painting is in the painting's own pixels, as
## tools/cut_store_parts.py crops it; everything else is in pixels of the 1920 px canvas.

@export_group("Painting")
## The least of the painting, from its top, that the mural takes: it never stretches.
@export var mural_foot: float = 278.0
## Where the plain wall ends over the wainscot: from here down nothing stretches.
@export var wall_foot: float = 616.0
## The counter's far edge, where its top meets the wainscot.
@export var counter_back: float = 792.0
## The counter's near edge, over its front.
@export var counter_front: float = 856.0
## Where the counter ends at its near edge, across.
@export var counter_end: float = 1500.0
## The doorway: its frame's outer left, the painting's right edge, its head and its sill.
@export var doorway: Rect2 = Rect2(1484.0, 238.0, 148.0, 545.0)

@export_group("Layout")
## The least margin at the left and right.
@export var side: float = 30.0
## How far what hangs on the wall keeps from the doorway's frame.
@export var door_gap: float = 6.0
## How far up from the counter's near edge the things on it stand.
@export var counter_foot: float = 4.0
## Over the sign, the booklet and the rail, whatever the page holds.
@export var top_gap: float = 14.0
## Under the sign and the rail: the least, and the most.
@export var header_gap: Vector2 = Vector2(6.0, 16.0)
## Between the cubbyholes and the board's top: the least, and the most.
@export var shelf_gap: Vector2 = Vector2(4.0, 16.0)
## The heading row's pieces, apart.
@export var header_split: float = 26.0
## A thing in a cubbyhole: the least it is drawn down to, and the tallest it stands.
@export var prop_height: Vector2 = Vector2(48.0, 80.0)
## How tall a thing that stands on the shelf itself is drawn.
@export var shelf_thing: float = 70.0
## The shelf's cubbyholes: the height they take before the gaps do, and the tallest they
## grow to with room to spare.
@export var shelf_height: Vector2 = Vector2(95.0, 120.0)
## Inside a cubbyhole, left, top, right and bottom: clear of its boards.
@export var cubby_inset: Vector4 = Vector4(9.0, 14.0, 9.0, 12.0)
## How far in from the cubbyhole sprite's left and right edges its posts' lit faces reach,
## in the sprite's pixels: a thing and its label may stand over a post's shaded inner side.
@export var post_face: Vector2 = Vector2(15.0, 16.0)
## Inside a cubbyhole, the least room between its posts' lit faces and the thing and label
## that stand between them.
@export var post_clear: float = 4.0
## Inside the cubbyhole the cards for the deck stand in, left, top, right and bottom: 8 px
## of air under its top board and inside its right post, and its middle as far under the
## cubbyholes' middle as the labels' (cubby_inset), so its tags and the labels share a line.
@export var rack_inset: Vector4 = Vector4(17.0, 22.0, 17.0, 20.0)
## Between a thing in a cubbyhole and its label.
@export var label_gap: float = 4.0
## Inside a label, left, top, right and bottom.
@export var label_inset: Vector4 = Vector4(21.0, 6.0, 21.0, 6.0)
## A price tag's green face, as shares of the tag's drawn height: from its left end to the
## eyelet's right edge (x), and in from its right end (y). A tag's words stand in the
## middle of the face at every height.
@export var tag_face: Vector2 = Vector2(0.53, 0.14)
## Inside a large price tag, on a stall's card or a Directive: the room beyond its face's
## edges at left and right, and the room over and under its words, more under than over, as
## the face's line holds more under its letters.
@export var tag_inset: Vector4 = Vector4(14.0, 7.0, 14.0, 11.0)
## Inside a small price tag, on the counter or on the shelf's deck cards: as tag_inset.
@export var small_tag_inset: Vector4 = Vector4(11.0, 2.0, 11.0, 2.0)
## Inside a scrap of paper a heading is lettered on, across and down.
@export var scrap_inset: Vector2 = Vector2(10.0, 0.0)
## Inside the sign's frame, left, top, right and bottom.
@export var sign_inset: Vector4 = Vector4(44.0, 26.0, 44.0, 28.0)
## How much of the big name's line is bare over its letters, and how much under them: the
## sign's lettering leaves both out.
@export var sign_trim: Vector2i = Vector2i(18, 14)
## The same of the Resentment's count on its slip.
@export var count_trim: Vector2i = Vector2i(11, 5)
## Inside a frame, all round.
@export var frame_inset: float = 24.0
## Between a print's words and its frame's inner edge at each side, past the frame's inset.
@export var print_clear: float = 10.0
## Inside a clipboard's board, left, top, right and bottom.
@export var clipboard_inset: Vector4 = Vector4(26.0, 21.0, 26.0, 22.0)
## How tall a clipboard's clip is.
@export var board_clip: float = 38.0
## How high a clipboard's clip stands over its board, the least between two boards.
@export var clip_rise: float = 24.0
## Inside the cork board's frame, all round.
@export var board_inset: float = 17.0
## Where the cork board's frame ends as painted, inside the board's box: left, top, right
## and bottom, in pixels. The wood is 15 px at the left and top; at the right and the foot
## a dark groove runs inside the wood and reads as the frame's edge, 19 px in (the atlas's
## board, rows 236 and 378 of its 399 by 257, less its 2 px of bleed).
@export var board_frame: Vector4 = Vector4(15.0, 15.0, 19.0, 19.0)
## The booklet cover's green face inside the booklet's box: left (right of its rings),
## top, right and bottom (over its page curl and its leaves' edges), in pixels. Each lies in
## the part's unstretched slice, so it holds at every size.
@export var booklet_face: Vector4 = Vector4(32.0, 6.0, 11.0, 16.0)
## The room between the booklet's face and the label on it, the same on every side.
@export var booklet_margin: float = 10.0
## How far the slip of true figures is tucked up over the booklet's foot, so that at
## Largest it ends over the frames on the shelf.
@export var books_tuck: float = 20.0
## Inside the calm patch on the booklet's cover, across and down.
@export var patch_inset: Vector2 = Vector2(12.0, 2.0)
## Inside the notice on the door, across and down.
@export var notice_inset: Vector2 = Vector2(18.0, 20.0)
## How much lower the notice's words stand than the middle of its paper, so they are in the
## middle of what its printed band leaves.
@export var notice_band: float = 4.0
## How much of the doorway, from its head, takes the press: its foot is behind what stands
## at the counter's end.
@export var door_reach: float = 0.8
## How far down the door its notice hangs, as a share of the doorway.
@export var notice_at: float = 0.42
## The share of its painted width a half-open door is drawn at: the rest is turned away.
@export var half_open_wide: float = 0.68
## How tall a clip on the rail is.
@export var clip_height: float = 26.0
## How far under the rail's top its slips hang.
@export var slip_drop: float = 18.0
## How tall the rail is.
@export var rail_height: float = 34.0
## How far the head row's rails and what hangs from them stop short of the arrival's Skip.
@export var skip_clear: float = 18.0
## A drawing pin's width on the board.
@export var pin_width: float = 19.0
## The width of the nail's head the booklet hangs on.
@export var nail_width: float = 27.0

@export_group("Light and shade")
## The paper of everything drawn in code in the room, as the painted papers are: the shelf
## label's ground at stage 0.
@export var paper_clean: Color = Color("fdd18d")
## The same at the most wear: the decayed label's ground.
@export var paper_worn: Color = Color("e0ae66")
## What is laid over the wall where a print stood, clean.
@export var bare_wall: Color = Color(1.0, 0.72, 0.55, 0.2)
## The same at the most wear.
@export var bare_wall_worn: Color = Color(0.8, 0.5, 0.38, 0.14)
## How far the paler wall where a print stood fades out at its edge, in pixels.
@export var bare_feather: float = 10.0
## The colour of a shadow in the room.
@export var shadow: Color = Color(0.07, 0.03, 0.02, 0.5)
## How far down a hanging thing's shadow falls, and how much further as it tips.
@export var hang_drop: Vector2 = Vector2(9.0, 7.0)
## How soft a hanging thing's shadow is, and how much softer as it tips.
@export var hang_soft: Vector2 = Vector2(10.0, 6.0)
## How soft the shadow a standing thing makes at its foot is.
@export var stand_soft: float = 8.0
## What every piece on the page is multiplied by after dark, in the black market.
@export var night: Color = Color(0.82, 0.8, 0.92)
## The light from the door, clean, and at the worst of the wear.
@export var daylight: Color = Color(1.0, 0.9, 0.66)
## The same light once the village has spoiled.
@export var spoiled_light: Color = Color(0.86, 0.36, 0.16)
## The dark behind the curtain.
@export var curtain_dark: Color = Color(0.04, 0.02, 0.05)
## How strong the light on the floor is with the door half open, and wide open.
@export var floor_light: Vector2 = Vector2(0.14, 0.42)

@export_group("Answers")
## How far a frame tips toward the hand, as a multiple of its size.
@export var tip_scale: float = 1.02
## Seconds it takes to tip.
@export var tip_time: float = 0.16
## How far a clipboard swings on its nail, in degrees.
@export var swing: float = 1.6
## How far a price tag swings on its string, in degrees.
@export var tag_swing: float = 2.2
## Seconds a swing takes to settle.
@export var swing_time: float = 0.7
## Seconds a curtain, a lid, a seal or the door takes to open.
@export var open_time: float = 0.16
## How far a thing gives as it changes, as a share of its height.
@export var give: float = 0.08
## The glow behind what the hand is on or what has the focus: a light gold, lighter than
## the wall and the shelf by at least 3 to 1, so it reads in grayscale too.
@export var glow_color: Color = Color("f2d27a")
## The arrival's light round a thing that lies on cream paper, where the gold above is
## the paper's own colour and does not show: a deeper amber, darker than the paper, so
## it reads there in grayscale too.
@export var glow_paper_color: Color = Color("c8800f")
## How far the glow reaches past the thing's shape, in pixels. At 10 px, with rings of
## 0.5, 0.26 and 0.12, three fresh readers of the cloud frames of 2026-11-30 took over a
## second to find the seat whose turn it was and the thing in focus.
@export var glow_reach: float = 14.0
## How strong each ring of the glow is, nearest first: copies of the shape that far out.
@export var glow_rings: PackedFloat32Array = PackedFloat32Array([0.62, 0.36, 0.18])
## How uneven the glow is round the thing, clean and at the most wear: grime on the light.
@export var glow_patchy: Vector2 = Vector2(0.12, 0.45)
## Called to (the arrival pointing at a thing), the glow is drawn a second time this many
## times further out, so it is found at a glance among things that are not lit.
@export var glow_call_reach: float = 1.8
## Seconds one breath of a called glow takes.
@export var glow_call_breath: float = 1.5
## The share of its strength a called glow keeps at the ebb of a breath.
@export var glow_call_low: float = 0.55
## Seconds of leaving through the door or the curtain.
@export var leave_time: float = 0.45
## How far the page is pushed into on the way out, as a multiple of its size.
@export var leave_scale: float = 1.5
## Seconds a torn coupon takes to fall.
@export var leaf_time: float = 0.8
## How far a torn coupon falls, across and down.
@export var leaf_fall: Vector2 = Vector2(34.0, 150.0)
## A torn coupon's size.
@export var leaf_size: Vector2 = Vector2(58.0, 26.0)
## How far a torn coupon turns as it falls, in degrees.
@export var leaf_turn: float = 38.0
