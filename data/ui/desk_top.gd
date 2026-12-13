class_name DeskTop
extends Resource
## Layout and look of the brigade office desk, the table seen from above. Painting values are in
## the painting's own pixels; everything else is in pixels of the 1920x1080 canvas. A taller
## screen shows more wood under the glass and moves nothing else.

@export_group("Painting")
## Size of the desk painting before it was cut into pieces, in its pixels.
@export var painting: Vector2 = Vector2(1672.0, 941.0)
## Rows of the painting held by the top piece (the rack and its shadow): from, to.
@export var top_rows: Vector2 = Vector2(40.0, 165.0)
## Columns and rows of the painting held by the side piece, right of the glass.
@export var side: Rect2 = Rect2(1330.0, 165.0, 342.0, 635.0)
## Rows of the painting held by the foot piece, down to the desk's near edge.
@export var foot_rows: Vector2 = Vector2(800.0, 941.0)
## The poster's paper inside its painted frame, in the poster's pixels: the part drawn under the
## glass.
@export var poster_paper: Rect2 = Rect2(48.0, 48.0, 1574.0, 850.0)
## Centre of the poster's sun, in poster pixels; the glass must show it.
@export var poster_sun: Vector2 = Vector2(847.0, 115.0)
## Centre of the peasant's face, in poster pixels; the glass must show it.
@export var poster_face: Vector2 = Vector2(845.0, 720.0)
## Least distance, in pixels, between the glass's edge and the centres of the sun and the face.
@export var poster_keep: float = 40.0

@export_group("Glass")
## The sheet of desk glass that every table piece is laid on. It starts just in from the
## screen's left edge so the corner clips show whole, stops short of the ledger and controls
## by enough to keep them 8 px off its right clips, and runs from under the rack to the desk's
## near edge.
@export var glass: Rect2 = Rect2(6.0, 140.0, 1536.0, 924.0)
## Width of the glass's bright bevel, in pixels.
@export var bevel_width: float = 1.5
## Bevel colour when clean.
@export var bevel: Color = Color(1.0, 0.97, 0.88, 0.55)
## Bevel colour at the most wear.
@export var bevel_worn: Color = Color(0.86, 0.8, 0.66, 0.4)
## Shade under the bevel, where the glass edge stands off the wood.
@export var edge_shade: Color = Color(0.08, 0.04, 0.02, 0.45)
## Size of a chip out of a corner at no wear (x) and at the most wear (y), in pixels.
@export var chips: Vector2 = Vector2(7.0, 16.0)
## Strength of the sheen across the glass.
@export var sheen: float = 0.06
## The sheen's two bands: width of the broad one, width of the thin one, and the gap between.
@export var sheen_bands: Vector3 = Vector3(150.0, 46.0, 120.0)
## Angle of the sheen from vertical, in degrees.
@export var sheen_lean: float = 24.0
## Cloudiness of the glass, a film over what is under it, at no wear (x) and the most wear (y).
@export var cloud: Vector2 = Vector2(0.03, 0.12)
## Colour of the film.
@export var film: Color = Color(0.86, 0.8, 0.66)
## Number of scratches on the glass at no wear (x) and at the most wear (y).
@export var scratches: Vector2i = Vector2i(5, 28)
## Shortest (x) and longest (y) scratch length, in pixels.
@export var scratch_length: Vector2 = Vector2(40.0, 220.0)
## Opacity of a scratch.
@export var scratch_alpha: float = 0.22
## Wear above which the glass is cracked.
@export var crack_from: float = 0.6
## Number of cracks running in from the corners at the most wear.
@export var cracks: int = 3
## Lighter bevel along the glass's top and left edges, where the lamp catches it.
@export var lit_bevel: Color = Color(1.0, 0.96, 0.84, 0.7)
## Width of the lit bevel, in pixels.
@export var lit_bevel_width: float = 2.0
## Offset of the glass's shadow on the wood outside it, across and down, in pixels.
@export var glass_shadow: Vector2 = Vector2(5.0, 7.0)
## Colour of the glass's shadow at its darkest, next to the edge.
@export var glass_shadow_ink: Color = Color(0.02, 0.01, 0.0, 0.5)
## Size of each brass corner clip: how far each arm reaches along the glass edge, and how broad
## it is, in pixels.
@export var clip_arm: Vector2 = Vector2(38.0, 13.0)
## Brass colour of the clips when clean; at stage 0 it is already a quarter tarnished.
@export var clip_brass: Color = Color(0.7, 0.53, 0.24)
## Tarnished brass colour, approached at the most wear.
@export var clip_tarnish: Color = Color(0.3, 0.28, 0.18)
## Offset of a card's contact shadow from the card, in the direction of the light.
@export var card_shadow_drop: Vector2 = Vector2(2.0, 5.0)
## Softness of a card's contact shadow, in pixels.
@export var card_shadow_soft: float = 5.0

@export_group("Grid")
## Inset of the board grid's left and right lines from the glass's left and right edges; its
## centre line is the glass's middle. Seats, the papers under them and the prompt's slip sit on
## the outer lines. The play, kitty, centred sheets, callouts and the tutor's slip in the top
## lane sit on the centre line (`TableDesk.centre_x`, `left_line`, `right_line`).
@export var margin: float = 48.0

@export_group("Layout")
## Top of the villagers' places, down the glass.
@export var seat_top: float = 146.0
## Width of a villager's place. The left place sits on the grid's left line and the right one on
## its right line, so they mirror about the centre line.
@export var seat_width: float = 380.0
## Top and size of the Cadre board, centred on the play's middle.
@export var board: Rect2 = Rect2(0.0, 168.0, 596.0, 140.0)
## The trick's box: half its width about the play's middle, its top and its height. It stops
## short of the Campaigns on its left.
@export var pile: Vector3 = Vector3(320.0, 380.0, 300.0)
## Height on which the claim sheet and audit slip are centred, between the seats and the hand.
@export var sheet_middle: float = 540.0
## Least gap between a sheet and the hand or the rack.
@export var sheet_gap: float = 8.0
## The hand's fan area. Its right end stops short of the controls so the lean of a full hand's
## last card, which reaches about 98 px past its middle, never runs under them.
@export var hand: Rect2 = Rect2(120.0, 830.0, 1016.0, 220.0)
## Greatest height of the stone paperweight on the first Campaign.
@export var weight_tall: float = 54.0
## Clearance of the paperweight from the first leaflet's right edge and its first words.
@export var weight_clear: float = 3.0
## Top of the strip under the glass that shows the player's role this round. Its left edge is
## the grid's left line and its width fits its words.
@export var you_top: float = 746.0
## The strip's margins around its words: left, top, right, foot. The top is narrow so the words
## sit just under the notice; the right end curls up about 10 px, so the right margin is that
## much wider to keep the words evenly placed.
@export var you_inset: Vector4 = Vector4(21.0, 4.0, 31.0, 6.0)
## Height of the strip's word area, from the words' top down to a lifted card's top; the strip's
## foot may lie under a lifted card.
@export var you_room: float = 46.0
## Distance the strip slides toward the hand while a card is chosen.
@export var you_stand_down: float = 6.0
## The ledger lying open on the wood right of the glass.
@export var ledger: Rect2 = Rect2(1560.0, 150.0, 340.0, 480.0)
## The ledger page's margins around its lines: spine side, top, outer edge, foot. The spine
## side leaves the margin rule `ledger_margin_gap` inside the paper's edge, and the outer edge
## is the paper's own, so scores sit on the paper.
@export var ledger_inset: Vector4 = Vector4(72.0, 40.0, 36.0, 60.0)
## Distance below a line's baseline at which its rule is inked, in pixels.
@export var ledger_rule_drop: float = 3.0
## Distance right of the margin rule at which the names' ink starts, in pixels.
@export var ledger_margin_gap: float = 8.0
## Distance inside the page's right margin at which the scores end, in pixels.
@export var ledger_score_inset: float = 6.0
## Gap between the column rule and the widest printed score, in pixels.
@export var ledger_column_gap: float = 6.0
## Ink of the page's line rules and column rule: faint blue, like ruled stock.
@export var ledger_rule_ink: Color = Color(0.3, 0.42, 0.6, 0.32)
## Ink of the margin rule, red.
@export var ledger_margin_ink: Color = Color(0.66, 0.16, 0.12, 0.36)
## Dark oxblood of the Work Points ledger's cloth cover where it lies in shadow, taken from the
## darkest twentieth of its stage-0 art. The kitty's tab (`KittyTab`) is cut from it; it is much
## darker than the vermilion used for signals.
@export var ledger_cover: Color = Color(0.518, 0.086, 0.075)
## Stroke widths, in pixels, of a hairline (x), the rule closing the totals (y) and the title's
## rule (z). The title's is the heaviest; at 2 px a heavier rule looked no heavier than a
## hairline, and at 3 px the closing rule looked as heavy as the title's.
@export var ledger_rule_width: Vector3 = Vector3(1.0, 2.4, 4.0)
## Share of a rule's strokes that are missing, at no wear (x) and at the most wear (y).
@export var ledger_rule_breaks: Vector2 = Vector2(0.03, 0.24)
## How far a rule wanders off its line, at no wear (x) and at the most wear (y), in pixels.
@export var ledger_rule_wander: Vector2 = Vector2(0.3, 0.9)
## Fraction of its ink a rule keeps at the most wear.
@export var ledger_rule_fade: float = 0.7
## Length of the pencil in the ledger's gutter.
@export var pencil_long: float = 230.0
## Centre of the pencil, from the ledger's top left. It lies on the spine, so in every pose of
## its tap it stays clear of the page's words.
@export var pencil_at: Vector2 = Vector2(28.0, 270.0)

@export_group("Rack")
## Extent of the rack's props: the left end where the first prop's paint starts, and the rack's
## length. Every prop is centred on the rack's line.
@export var rack: Rect2 = Rect2(84.0, 0.0, 1752.0, 104.0)
## Columns of the top piece, in painting pixels, where the rack's painted face starts and ends
## at the rack's line, the same at every stage: its first lit column at the left and the first
## of its dark end at the right. Menu's plate ends as far inside the one end as the rack's first
## prop starts inside the other.
@export var shelf_face: Vector2 = Vector2(62.0, 1608.0)
## Rows of the top piece where the rack's face is painted: its back edge and its front edge,
## over the lip. The rack's line, on which every prop is centred, is halfway between.
@export var rack_face: Vector2 = Vector2(20.0, 91.0)
## Gap between the paint of two neighbouring props on the rack, in pixels.
@export var rack_gap: float = 18.0
## Narrowest the Quota's bar shrinks to when the rack runs out of room, before the gaps narrow.
@export var quota_least: float = 170.0
## Height of the calendar: its rings and page edges inside the rack's face.
@export var calendar_tall: float = 90.0
## The calendar's painted leaf, as insets from each edge of the sprite, in sprite pixels: left,
## under the rings' red band, right (the page edges beside it), and over the page edges under it.
@export var calendar_plate: Vector4 = Vector4(6.0, 46.0, 15.0, 21.0)
## Padding kept on each side of the longest line of the run's place text on the calendar leaf,
## in pixels.
@export var calendar_pad: float = 14.0
## Size of the Quota's bar, in pixels, in a plate inset by the label's inset; a plate inset by
## the paint (`RackGauge`) gives it more width and takes some height.
@export var quota_bar: Vector2 = Vector2(300.0, 30.0)
## Size of each meter's bar, in pixels.
@export var meter_bar: Vector2 = Vector2(150.0, 18.0)
## A gauge plate's paper face: where the brass rim's inner rule ends, as insets from each side
## of the sprite in sprite pixels (left, top, right, bottom; see `RackGauge`). Each is the line
## inside the rule's darkest line; the foot's bevel above its rule is paper shade.
@export var plate_face: Vector4 = Vector4(10.0, 10.0, 10.0, 8.0)
## Padding a gauge's bar keeps from its plate's face on the left, right and foot, and its name
## keeps from the top and left, in pixels: 3 px clear of the rim's rivets. The bar takes what the
## plate's room leaves.
@export var plate_pad: float = 12.0
## Least height of a gauge's bar, in pixels; a plate too short for it grows (`RackGauge`).
@export var bar_least: float = 10.0
## Width of the seal stamped on the Quota bar once it is met.
@export var seal_width: float = 92.0
## Height of the grain sack and the suggestion box beside their gauges.
@export var meter_thing: float = 78.0
## Colour of the ground a meter's bar is inked on: the paper's own, slightly darker.
@export var bar_ground: Color = Color(0.24, 0.16, 0.09, 0.16)
## Colour of the rule inked around a meter's bar.
@export var bar_rule: Color = Color(0.17, 0.11, 0.06, 0.8)
## Ink of the Famine bar (grain) and the Denunciation bar (Zeal red), dark enough for 3:1
## contrast against the ground in colour and in grayscale at any length.
@export var meter_inks: PackedColorArray = PackedColorArray([Color("7a5210"), Color("a82b18")])
## Colour of the ticks inked across a meter's bar at its bands, fainter than its fill.
@export var bar_tick: Color = Color(0.17, 0.11, 0.06, 0.5)
## How far a meter's bar reaches up into the space under its name's capitals, in pixels.
@export var meter_rise: int = 2
## Seconds after the table opens before a meter change made while it was away plays.
@export var catch_up_after: float = 0.6
## Height of the keys hanging on their hook beside Menu.
@export var keys_tall: float = 66.0
## Seconds a gauge's bar takes to reach a new value.
@export var fill_time: float = 0.6

@export_group("Rules booklet")
## The open booklet's two pages on the desk at 1920x1080; a taller screen centres it.
@export var spread: Rect2 = Rect2(250.0, 92.0, 1420.0, 850.0)
## A page's margins around its words: outer edge, top, spine side, foot.
@export var page_margin: Vector4 = Vector4(56.0, 52.0, 48.0, 64.0)
## Width of the shadow down the spine, on each side of it.
@export var spine: float = 34.0
## Darkest shade down the spine.
@export var spine_shade: Color = Color(0.2, 0.12, 0.05, 0.4)
## Colour of the shadow the booklet casts on the desk.
@export var booklet_shadow: Color = Color(0.03, 0.02, 0.01, 0.55)
## Offset of the booklet's shadow, down and right.
@export var booklet_drop: Vector2 = Vector2(10.0, 14.0)
## Colour of the rule around each page's edge.
@export var page_edge: Color = Color(0.36, 0.25, 0.14, 0.6)
## How far the booklet's red cloth cover shows past its pages.
@export var cover: float = 14.0
## Colour of the cover's cloth.
@export var cover_cloth: Color = Color(0.5, 0.11, 0.08)
## Colour of the cover's worn edge.
@export var cover_edge: Color = Color(0.22, 0.05, 0.03)
## Page edges stacked under each page at its outer side and foot: how many show, and how far
## apart.
@export var page_stack: Vector2i = Vector2i(4, 2)
## Size of a turned-up page corner, which is the pager's control: at least 56 px each way.
@export var page_corner: float = 64.0
## Gap between the cover's foot and the Close plate under the book.
@export var close_gap: float = 12.0
## The running head's rule under the open part's name (`RunningHead`): its share of the name's
## width (all of it) and its weight in pixels, twice a link's.
@export var head_rule: Vector2 = Vector2(1.0, 2.0)
## Body text size at Standard; one size through the booklet.
@export var body_size: int = 20
## Heading text size at Standard; one size through the booklet.
@export var heading_size: int = 28
## Space between lines of body text, in pixels.
@export var leading: int = 4
## Space between paragraphs, in pixels.
@export var paragraph: int = 12
## Gap between a hand type's columns, in pixels.
@export var column_gap: float = 24.0
## Seconds the booklet takes to rise from its place among the controls.
@export var rise_time: float = 0.2
## Scale the booklet starts at as it rises.
@export var rise_from: float = 0.2

@export_group("Seats")
## A registration card's margins inside its red rule: left, top, right, foot.
@export var card_inset: Vector4 = Vector4(26.0, 28.0, 30.0, 30.0)
## Distance from the card's left to the scrap that holds a villager's words.
@export var scrap_from: float = 14.0
## How much of the scrap's top is hidden under the card's foot.
@export var scrap_hide: float = 10.0
## The scrap's torn edge as drawn, before its flat paper begins: left, right and foot.
@export var scrap_edge: Vector3 = Vector3(6.0, 6.0, 6.0)
## Distance from the card's foot to the tops of the first line's capitals.
@export var scrap_cap_gap: float = 12.0
## Distance from the last line's baseline to the scrap's torn foot.
@export var scrap_base_gap: float = 13.0
## Distance from the widest line to the scrap's torn edge at each side.
@export var scrap_side: float = 14.0
## Narrowest the scrap can be, however short its words.
@export var scrap_least: float = 120.0
## Spacing between neighbouring card backs in a villager's fan, in pixels.
@export var fan_step: float = 9.0
## Most backs the fan shows, however many cards are left.
@export var fan_most: int = 7
## Least corner radius of a back in the fan, in pixels: a card's own radius scaled to the back's
## size is under a pixel and would look square.
@export var fan_corner: float = 4.0
## Width of the dark edge around each back, in pixels.
@export var fan_edge: float = 1.0
## Colour of the dark edge around each back.
@export var fan_edge_ink: Color = Color(0.1, 0.05, 0.03, 0.85)
## Rotation of the fan's cards relative to the front one, the last the most, in degrees.
@export var fan_turn: float = 9.0
## Width of the clip holding the portrait to the card.
@export var card_clip: float = 34.0
## Where the box of a household's hunger stamp ends, as a distance in from the right edge of its
## record card's paint, in pixels. The stamp crosses the card's red rule into the margin, as a
## careless stamp would, with its middle level with the middle of the name's capitals.
@export var mark_ration_right: float = 5.0
## Tilt of the hunger stamp, in radians: its left end up, away from the clip.
@export var mark_ration_tilt: float = 0.08
## Top of the slip clipped across the photograph's foot while a household is under review, in
## the portrait's pixels. It ends at the photograph's right edge and its width fits its words.
@export var mark_slip_top: float = 108.0
## Height of the slip, in pixels.
@export var mark_slip_tall: float = 28.0
## Where the reeducation stamp's box starts, across the card's bottom left corner, in the
## portrait's pixels: its left edge and its foot.
@export var mark_band_corner: Vector2 = Vector2(-16.0, 140.0)
## Tilt of the reeducation stamp, in radians.
@export var mark_band_tilt: float = -0.2
## Font size of the words on the slip and the stamp. They are art, so they keep this size: the
## least `TextSize` allows.
@export var mark_type: int = 14
## How a starving household's photograph is drained (`ClipPortrait.drain`): the share of its
## colour kept, a tenth or less, and of its light.
@export var mark_drain: Vector2 = Vector2(0.06, 0.85)
## Inner edges of a registration card's red rule, from its left, top, right and foot.
@export var card_rule: Vector4 = Vector4(18.0, 24.0, 23.0, 26.0)
## Height of the role row's band at Standard. Both cards keep it, with or without a role or the
## placard, so their rows align; the role line is centred in it and the placard sits in it. The
## line's share grows with the text size; `role_room` does not.
@export var role_band: float = 40.0
## Space in the role row's band beside its line, for the placard's gap and shadow.
@export var role_room: float = 12.0
## Least distance of the placard's top below the fan's foot as drawn.
@export var role_gap: float = 4.0
## The placard's shadow on the card: how far it falls down (x) and how soft it is (y).
@export var placard_shadow: Vector2 = Vector2(2.0, 3.0)
## Least distance the placard's shadow keeps inside the card's red rule.
@export var placard_rule_clear: float = 6.0
## The placard's width at Standard; wider where its word needs it.
@export var placard_width: float = 124.0
## The board in the placard's painting, with its string and surrounding air cut away, in the
## painting's pixels.
@export var placard_board: Rect2 = Rect2(3.0, 42.0, 184.0, 79.0)
## Area where the word may sit on the board, in the painting's pixels.
@export var placard_words: Rect2 = Rect2(36.0, 50.0, 122.0, 64.0)
## The two eyelets the board is tacked to the card through: x and y across, z down.
@export var placard_eyelets: Vector3 = Vector3(26.5, 167.5, 58.0)
## Colour of the tacks holding the placard to the card.
@export var tack_ink: Color = Color(0.2, 0.14, 0.08, 0.9)

@export_group("Tutor")
## Padding of Wang's slip in the tutorial (`TutorialSlip`): from the scrap's torn paint, as it
## falls beside them, to his face at the left and top, and to the lowest element at the foot.
@export var tutor_pad: float = 18.0
## Gap between Wang's face and his words.
@export var tutor_face_gap: float = 16.0
## Gap between the foot of Wang's face and the plate under it.
@export var tutor_plate_gap: float = 12.0

@export_group("Controls")
## The controls' area at the player's right hand: the prompt's slip on the glass, as wide as
## `prompt_width` and ending on the grid's right line, and the props on the wood under the
## ledger at its right. Its foot is fixed; a taller prompt grows up into the empty glass.
@export var actions: Rect2 = Rect2(1236.0, 640.0, 668.0, 416.0)
## Width of the prompt's slip, back from the grid's right line: wide enough to keep the longest
## prompt to three lines at the largest text size, and clear of the hand's last card.
@export var prompt_width: float = 284.0
## The slip's painted border before its flat paper begins: left and right from the edge of its
## paint (its art's clear margin is measured by `ArtSilhouette`), top and foot from its box.
@export var prompt_edge: Vector4 = Vector4(2.0, 1.0, 2.0, 3.0)
## Distance the slip's paint keeps clear of the glass's lit lower bevel, in pixels.
@export var prompt_foot: float = 8.0
## Distance from the slip's paper to its words: at each side (x), and to the first line's
## capitals and from the last line's baseline (y).
@export var prompt_gap: Vector2 = Vector2(14.0, 12.0)
## Where the props start across, from the area's left edge.
@export var things_from: float = 320.0
## Gap between props, across (x) and down (y). Down is 8 px so a prop's open picture keeps 8 px
## from the plate above it.
@export var thing_gap: Vector2 = Vector2(8.0, 8.0)
## Gap between a prop's foot and its label, in pixels.
@export var thing_foot: float = 6.0
## Height of a prop over its label.
@export var thing_tall: float = 72.0
## Height of the stamp over its label; the stamp is the primary control.
@export var stamp_tall: float = 88.0
## Seconds a pressed prop takes to respond: the stamp down, the mug set down, the tile turned.
@export var press_time: float = 0.08
