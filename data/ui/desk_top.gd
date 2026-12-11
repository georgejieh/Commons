class_name DeskTop
extends Resource
## Where things are on the brigade office's desk, the table seen from above (ADR 0046), how
## they stand on it and how they answer the hand. What lies on a painting is in that
## painting's own pixels; everything else is in pixels of the 1920 px canvas at 1920x1080.
## A taller screen shows more wood under the glass and moves nothing else.

@export_group("Painting")
## The desk painting's size, in its pixels, before it was cut into pieces.
@export var painting: Vector2 = Vector2(1672.0, 941.0)
## The rows of the painting the top piece holds, the rack and its shadow: from, to.
@export var top_rows: Vector2 = Vector2(40.0, 165.0)
## The columns and rows of the painting the side piece holds, right of the glass.
@export var side: Rect2 = Rect2(1330.0, 165.0, 342.0, 635.0)
## The rows of the painting the foot piece holds, down to the desk's near edge.
@export var foot_rows: Vector2 = Vector2(800.0, 941.0)
## The poster's own paper inside its painted frame, in the poster's pixels: what is drawn
## under the glass.
@export var poster_paper: Rect2 = Rect2(48.0, 48.0, 1574.0, 850.0)
## The middle of the poster's sun, in its pixels: the glass must show it.
@export var poster_sun: Vector2 = Vector2(847.0, 115.0)
## The middle of the peasant's face, in the poster's pixels: the glass must show it.
@export var poster_face: Vector2 = Vector2(845.0, 720.0)
## The least the sun's and the face's middles stand inside the glass's edge, in pixels.
@export var poster_keep: float = 40.0

@export_group("Glass")
## The sheet of desk glass, the board every piece on the table is laid from: from just in
## from the screen's left edge, so its corner clips show whole, to short of the ledger and
## the controls by as much as keeps them 8 px off its right clips, and from under the
## rack to the desk's near edge.
@export var glass: Rect2 = Rect2(6.0, 140.0, 1536.0, 924.0)
## The width of the glass's bright bevel, in pixels.
@export var bevel_width: float = 1.5
## The bevel's light, clean.
@export var bevel: Color = Color(1.0, 0.97, 0.88, 0.55)
## The bevel's light at the most wear.
@export var bevel_worn: Color = Color(0.86, 0.8, 0.66, 0.4)
## The dark under the bevel, where the glass's edge stands off the wood.
@export var edge_shade: Color = Color(0.08, 0.04, 0.02, 0.45)
## How big a chip out of a corner is, at no wear (x) and at the most (y), in pixels.
@export var chips: Vector2 = Vector2(7.0, 16.0)
## How strong the sheen across the glass is.
@export var sheen: float = 0.06
## The sheen's two bands: the broad one's width, the thin one's, and the gap between them.
@export var sheen_bands: Vector3 = Vector3(150.0, 46.0, 120.0)
## How far the sheen leans from upright, in degrees.
@export var sheen_lean: float = 24.0
## How cloudy the glass is, clean (x) and at the most wear (y): a film over what is under.
@export var cloud: Vector2 = Vector2(0.03, 0.12)
## The film's colour.
@export var film: Color = Color(0.86, 0.8, 0.66)
## How many scratches the glass has, at no wear (x) and at the most (y).
@export var scratches: Vector2i = Vector2i(5, 28)
## How long a scratch is, shortest (x) and longest (y), in pixels.
@export var scratch_length: Vector2 = Vector2(40.0, 220.0)
## How faint a scratch is.
@export var scratch_alpha: float = 0.22
## The wear past which the glass is cracked.
@export var crack_from: float = 0.6
## How many cracks run in from its corners at the most wear.
@export var cracks: int = 3
## The lighter bevel along the glass's top and left edges, where the lamp catches it.
@export var lit_bevel: Color = Color(1.0, 0.96, 0.84, 0.7)
## The lit bevel's width, in pixels.
@export var lit_bevel_width: float = 2.0
## How far the glass's shadow falls on the wood outside it, across and down, in pixels.
@export var glass_shadow: Vector2 = Vector2(5.0, 7.0)
## The glass's shadow on the wood at its darkest, next to the edge.
@export var glass_shadow_ink: Color = Color(0.02, 0.01, 0.0, 0.5)
## Each brass corner clip: how far each arm reaches along the glass's edge, and how broad
## it is, in pixels.
@export var clip_arm: Vector2 = Vector2(38.0, 13.0)
## The clips' brass, clean; at stage 0 it is already a quarter tarnished.
@export var clip_brass: Color = Color(0.7, 0.53, 0.24)
## The clips' brass tarnished, which it nears at the most wear.
@export var clip_tarnish: Color = Color(0.3, 0.28, 0.18)
## How far a card's contact shadow falls from it, down the light.
@export var card_shadow_drop: Vector2 = Vector2(2.0, 5.0)
## How soft a card's contact shadow is, in pixels.
@export var card_shadow_soft: float = 5.0

@export_group("Grid")
## The board's grid (ADR 0046): its centre line is the glass's own middle, and its left
## and right lines stand this far in from the glass's left and right edges. The seats,
## the papers under them and the prompt's slip stand on the outer lines; the play, the
## kitty, the centred sheets, the callouts and the tutor's slip in the top lane on the
## centre line (TableDesk.centre_x, left_line, right_line).
@export var margin: float = 48.0

@export_group("Layout")
## Where the villagers' places start, down the glass.
@export var seat_top: float = 146.0
## A villager's place's width. The left place stands on the grid's left line, the right
## one on its right line, so the two mirror about the centre line.
@export var seat_width: float = 380.0
## The Cadre board's top and size, centred on the play's middle.
@export var board: Rect2 = Rect2(0.0, 168.0, 596.0, 140.0)
## The trick's box: half its width about the play's middle, its top and its height. It
## stops short of the Campaigns at its left.
@export var pile: Vector3 = Vector3(320.0, 380.0, 300.0)
## The height the claim sheet and the audit slip centre on, between the seats and the hand.
@export var sheet_middle: float = 540.0
## The least gap between a sheet and the hand or the rack.
@export var sheet_gap: float = 8.0
## The hand's fan: its right end stops short of the controls, so the lean of a full hand's
## last card, which reaches about 98 px past its middle, never runs under them.
@export var hand: Rect2 = Rect2(120.0, 830.0, 1016.0, 220.0)
## How tall the stone paperweight on the first Campaign stands, at most.
@export var weight_tall: float = 54.0
## The paperweight's clearance from the first leaflet's right edge and its first words.
@export var weight_clear: float = 3.0
## The top of the strip under the glass that says what the player is this round; its left
## edge is the grid's left line, and it is as long as its words.
@export var you_top: float = 746.0
## The strip's margins round its words: left, top, right, foot. Its top is narrow, so the
## words stand where the line always stood, just under the notice; its right end curls up
## about 10 px, so the right margin is that much wider and the words stand evenly.
@export var you_inset: Vector4 = Vector4(21.0, 4.0, 31.0, 6.0)
## The room the strip's words stand in, from their top down to a lifted card's top; the
## strip's foot may lie under a lifted card.
@export var you_room: float = 46.0
## How far the strip slides toward the hand as it stands down while a card is chosen.
@export var you_stand_down: float = 6.0
## The ledger lying open on the wood right of the glass.
@export var ledger: Rect2 = Rect2(1560.0, 150.0, 340.0, 480.0)
## The ledger page's margins round its lines: the spine's side, top, outer edge, foot.
## The spine's side leaves the margin rule ledger_margin_gap inside the paper's edge, and
## the outer edge is the paper's own, so the scores stand on the paper.
@export var ledger_inset: Vector4 = Vector4(72.0, 40.0, 36.0, 60.0)
## How far under a line's baseline its rule is inked, in pixels.
@export var ledger_rule_drop: float = 3.0
## How far right of the margin rule the names' ink starts, in pixels.
@export var ledger_margin_gap: float = 8.0
## How far inside the page's right margin the scores end, in pixels.
@export var ledger_score_inset: float = 6.0
## The gap between the column rule and the widest score the ledger prints, in pixels.
@export var ledger_column_gap: float = 6.0
## The ink of the page's line rules and its column rule: faint blue, as ruled stock is.
@export var ledger_rule_ink: Color = Color(0.3, 0.42, 0.6, 0.32)
## The ink of the margin rule, red.
@export var ledger_margin_ink: Color = Color(0.66, 0.16, 0.12, 0.36)
## The oxblood of the Work Points ledger's cloth cover where it lies in shadow, read from
## its stage-0 art (the darkest twentieth of its red, 841613): the kitty's tab is cut from
## it (KittyTab), a red far darker than the vermilion that means a signal.
@export var ledger_cover: Color = Color(0.518, 0.086, 0.075)
## How broad a hairline (x), the rule that closes the totals (y) and the title's rule (z)
## are, in pixels: the title's is the heaviest on the page. At 2 px a heavier rule read no
## heavier than a hairline across two rows of pixels (the seventh render), and at 3 px the
## closing rule read heavier than the title's of the same width (the eighth).
@export var ledger_rule_width: Vector3 = Vector3(1.0, 2.4, 4.0)
## The share of a rule's strokes that are missing, at no wear (x) and at the most (y).
@export var ledger_rule_breaks: Vector2 = Vector2(0.03, 0.24)
## How far a rule wanders off its line, at no wear (x) and at the most (y), in pixels.
@export var ledger_rule_wander: Vector2 = Vector2(0.3, 0.9)
## How much of its ink a rule keeps at the most wear.
@export var ledger_rule_fade: float = 0.7
## How long the pencil in the ledger's gutter lies.
@export var pencil_long: float = 230.0
## Where the pencil's middle lies, from the ledger's top left: on the spine, so in every
## pose of its tap it stays clear of the page's words.
@export var pencil_at: Vector2 = Vector2(28.0, 270.0)

@export_group("Rack")
## Where the rack's things stand along it: the left end the first thing's paint starts on,
## and the rack's length. Every thing stands with its middle on the rack's line.
@export var rack: Rect2 = Rect2(84.0, 0.0, 1752.0, 104.0)
## The columns of the top piece where the rack's painted face starts and ends at the rack's
## line, in the painting's pixels, the same at every stage: its first lit column at the left
## and the first of its dark end at the right. Menu's plate ends as far inside the one end
## as the rack's first thing starts inside the other.
@export var shelf_face: Vector2 = Vector2(62.0, 1608.0)
## The rows of the top piece where the rack's face is painted: its back edge and its front
## edge, over the lip. The rack's line, every thing's middle on it, is halfway between.
@export var rack_face: Vector2 = Vector2(20.0, 91.0)
## Between the paint of two neighbours on the rack, in pixels.
@export var rack_gap: float = 18.0
## The narrowest the Quota's bar gives way to when the rack runs out of room, before the
## gaps narrow.
@export var quota_least: float = 170.0
## How tall the calendar stands: its rings and its page edges inside the rack's face.
@export var calendar_tall: float = 90.0
## The calendar's painted leaf, in the sprite's own pixels, in from each edge: left, under
## the rings' red band, right (the page edges beside it), and over the page edges under it.
@export var calendar_plate: Vector4 = Vector4(6.0, 46.0, 15.0, 21.0)
## The leaf the run's place keeps each side of its longest line, in pixels.
@export var calendar_pad: float = 14.0
## The Quota's bar, in pixels, in a plate inset by the label's inset; a plate inset by paint
## (RackGauge) gives it more width and takes some height.
@export var quota_bar: Vector2 = Vector2(300.0, 30.0)
## Each meter's bar, in pixels.
@export var meter_bar: Vector2 = Vector2(150.0, 18.0)
## A gauge plate's paper face, where its brass rim's inner rule ends, in from each side of
## its sprite in the sprite's own pixels: left, top, right, bottom (RackGauge). Each is the
## line inside the rule's darkest line; the foot's bevel above its rule is paper's shade.
@export var plate_face: Vector4 = Vector4(10.0, 10.0, 10.0, 8.0)
## The pad a gauge's bar keeps from its plate's face on the left, the right and the foot,
## and its name from the top and the left, in pixels: 3 px clear of the rim's rivets. The
## bar takes what the plate's room leaves.
@export var plate_pad: float = 12.0
## The least a gauge's bar stands, in pixels; a plate too short for it grows (RackGauge).
@export var bar_least: float = 10.0
## The width of the seal stamped on the Quota bar once it is met.
@export var seal_width: float = 92.0
## How tall the grain sack and the suggestion box stand beside their gauges.
@export var meter_thing: float = 78.0
## The ground a meter's bar is inked on: the paper's own, a little darker.
@export var bar_ground: Color = Color(0.24, 0.16, 0.09, 0.16)
## The rule inked round a meter's bar.
@export var bar_rule: Color = Color(0.17, 0.11, 0.06, 0.8)
## The Famine and the Denunciation bars' ink, grain and the Zeal's red, dark enough to stand
## 3:1 against the ground in colour and in grayscale at any length.
@export var meter_inks: PackedColorArray = PackedColorArray([Color("7a5210"), Color("a82b18")])
## The ticks inked across a meter's bar at its bands, quieter than its fill.
@export var bar_tick: Color = Color(0.17, 0.11, 0.06, 0.5)
## How far a meter's bar reaches up into the room under its name's capitals, in pixels.
@export var meter_rise: int = 2
## Seconds after a table opens before a meter's change made while it was away plays.
@export var catch_up_after: float = 0.6
## How tall the keys hang on their hook beside Menu.
@export var keys_tall: float = 66.0
## Seconds a gauge's bar takes to reach a new value.
@export var fill_time: float = 0.6

@export_group("Rules booklet")
## The open booklet's two pages on the desk, at 1920x1080; a taller screen centres it.
@export var spread: Rect2 = Rect2(250.0, 92.0, 1420.0, 850.0)
## A page's margins round its words: outer edge, top, spine side, foot.
@export var page_margin: Vector4 = Vector4(56.0, 52.0, 48.0, 64.0)
## How wide the shadow down the spine is, each side of it.
@export var spine: float = 34.0
## The shade down the spine at its darkest.
@export var spine_shade: Color = Color(0.2, 0.12, 0.05, 0.4)
## The shadow the booklet casts on the desk.
@export var booklet_shadow: Color = Color(0.03, 0.02, 0.01, 0.55)
## How far down and right the booklet's shadow falls.
@export var booklet_drop: Vector2 = Vector2(10.0, 14.0)
## The rule round each page's edge.
@export var page_edge: Color = Color(0.36, 0.25, 0.14, 0.6)
## How far the booklet's red cloth cover shows past its pages.
@export var cover: float = 14.0
## The cover's cloth.
@export var cover_cloth: Color = Color(0.5, 0.11, 0.08)
## The cover's worn edge.
@export var cover_edge: Color = Color(0.22, 0.05, 0.03)
## The page edges stacked under each page at its outer side and foot: how many show, and
## how far apart.
@export var page_stack: Vector2i = Vector2i(4, 2)
## A turned-up page corner's size, the pager's control: at least 56 px each way.
@export var page_corner: float = 64.0
## The gap between the cover's foot and the Close plate under the book.
@export var close_gap: float = 12.0
## The running head's rule under the open part's name (RunningHead): its share of the
## name's width, all of it, and its weight in pixels, twice a link's.
@export var head_rule: Vector2 = Vector2(1.0, 2.0)
## The body's type at Standard: one size through the booklet.
@export var body_size: int = 20
## A heading's type at Standard: one size through the booklet.
@export var heading_size: int = 28
## The space between lines of the body, in pixels.
@export var leading: int = 4
## The space between paragraphs, in pixels.
@export var paragraph: int = 12
## Between a hand type's columns, in pixels.
@export var column_gap: float = 24.0
## Seconds the booklet takes to come up from its place among the controls.
@export var rise_time: float = 0.2
## How small it starts as it comes up.
@export var rise_from: float = 0.2

@export_group("Seats")
## A registration card's margins inside its red rule: left, top, right, foot.
@export var card_inset: Vector4 = Vector4(26.0, 28.0, 30.0, 30.0)
## How far in from the card's left the scrap a villager's words are on lies.
@export var scrap_from: float = 14.0
## How much of the scrap's top lies hidden under the card's foot.
@export var scrap_hide: float = 10.0
## The scrap's torn edge as drawn, before its flat paper begins: left, right and foot.
@export var scrap_edge: Vector3 = Vector3(6.0, 6.0, 6.0)
## From the card's foot to the tops of the first line's capitals.
@export var scrap_cap_gap: float = 12.0
## From the last line's baseline to the scrap's torn foot.
@export var scrap_base_gap: float = 13.0
## From the widest line to the scrap's torn edge at each side.
@export var scrap_side: float = 14.0
## The narrowest the scrap is, however short its words.
@export var scrap_least: float = 120.0
## How far each card back in a villager's fan stands from the next, in pixels.
@export var fan_step: float = 9.0
## The most backs the fan shows, however many cards are left.
@export var fan_most: int = 7
## The least radius a back's corners are cut round at in the fan, in pixels: a card's own,
## scaled to the back's size, comes out under a pixel and reads square.
@export var fan_corner: float = 4.0
## The dark edge round each back, in pixels.
@export var fan_edge: float = 1.0
## The ink of the dark edge round each back.
@export var fan_edge_ink: Color = Color(0.1, 0.05, 0.03, 0.85)
## How far the fan's cards turn from the front one, the last the most, in degrees.
@export var fan_turn: float = 9.0
## The width of the clip holding the portrait to the card.
@export var card_clip: float = 34.0
## How far in from the right edge of a household's record card's paint its hunger stamp's
## box ends (ADR 0048), in pixels: across the card's red rule into its margin, as a careless
## stamp lies, with its middle level with the middle of the name's capitals.
@export var mark_ration_right: float = 5.0
## The hunger stamp's tilt, in radians: its left end up, away from the clip.
@export var mark_ration_tilt: float = 0.08
## The top of the slip clipped across the photograph's foot while a household is under
## review, in the portrait's pixels; it ends at the photograph's right edge and is as long
## as its words need.
@export var mark_slip_top: float = 108.0
## The slip's height, in pixels.
@export var mark_slip_tall: float = 28.0
## Where the reeducation stamp's box starts, across the card's bottom left corner, in the
## portrait's pixels: its left edge, and its foot.
@export var mark_band_corner: Vector2 = Vector2(-16.0, 140.0)
## The reeducation stamp's tilt, in radians.
@export var mark_band_tilt: float = -0.2
## The type of the words on the slip and the stamp, which are art and keep their size:
## TextSize's least.
@export var mark_type: int = 14
## A starving household's photograph drained (ClipPortrait.drain): the share of its colour
## kept, a tenth or less, and of its light.
@export var mark_drain: Vector2 = Vector2(0.06, 0.85)
## The inner edges of a registration card's red rule, from its left, top, right and foot.
@export var card_rule: Vector4 = Vector4(18.0, 24.0, 23.0, 26.0)
## The role row's band at Standard. Both cards keep it, with or without a role or the
## placard, so their rows stand level; the role line is centred in it and the placard
## stands in it. Its line's share grows with the text size, its role_room does not.
@export var role_band: float = 40.0
## The room in the role row's band beside its line, for the placard's gap and its shadow.
@export var role_room: float = 12.0
## The least the placard's top stands under the fan's foot as drawn.
@export var role_gap: float = 4.0
## The placard's shadow on the card: how far it falls down (x) and how soft it is (y).
@export var placard_shadow: Vector2 = Vector2(2.0, 3.0)
## The least the placard's shadow keeps inside the card's red rule.
@export var placard_rule_clear: float = 6.0
## The placard's width at Standard; wider where its word needs it.
@export var placard_width: float = 124.0
## The board in the placard's painting, its string and its air cut away, in its pixels.
@export var placard_board: Rect2 = Rect2(3.0, 42.0, 184.0, 79.0)
## Where the word may stand on the board, in the painting's pixels.
@export var placard_words: Rect2 = Rect2(36.0, 50.0, 122.0, 64.0)
## The board's two eyelets it is tacked to the card through, across (x, y) and down (z).
@export var placard_eyelets: Vector3 = Vector3(26.5, 167.5, 58.0)
## The tacks holding the placard to the card.
@export var tack_ink: Color = Color(0.2, 0.14, 0.08, 0.9)

@export_group("Tutor")
## Wang's slip in the arrival (TutorialSlip): from the scrap's torn paint, as it falls beside
## them, to his face at the left and the top and to what stands lowest at the foot.
@export var tutor_pad: float = 18.0
## Between Wang's face and his words.
@export var tutor_face_gap: float = 16.0
## Between the foot of Wang's face and the plate under it.
@export var tutor_plate_gap: float = 12.0

@export_group("Controls")
## The controls' place at the player's right hand: the prompt's slip on the glass, as
## wide as prompt_width and ending on the grid's right line, and the things on the wood
## under the ledger at its right. Its foot holds; a taller prompt grows up into the empty
## glass.
@export var actions: Rect2 = Rect2(1236.0, 640.0, 668.0, 416.0)
## How wide the prompt's slip is, back from the grid's right line: as wide as keeps the
## longest prompt to three lines at the largest text and the slip clear of the hand's
## last card.
@export var prompt_width: float = 284.0
## The slip's painted border, before its flat paper begins: left and right from the edge
## of its paint (its art's clear margin is measured, ArtSilhouette), top and foot from its
## box.
@export var prompt_edge: Vector4 = Vector4(2.0, 1.0, 2.0, 3.0)
## How far the slip's paint stands clear of the glass's lit lower bevel, in pixels.
@export var prompt_foot: float = 8.0
## From the slip's paper to its words: at each side (x), and to the first line's capitals
## and from the last line's baseline (y).
@export var prompt_gap: Vector2 = Vector2(14.0, 12.0)
## Where the things start across, from the place's left edge.
@export var things_from: float = 320.0
## Between the things, across (x) and down (y): down, so a thing's open picture keeps 8 px
## from the plate above it.
@export var thing_gap: Vector2 = Vector2(8.0, 8.0)
## The gap between a thing's foot and its label, in pixels.
@export var thing_foot: float = 6.0
## How tall a thing lies over its label.
@export var thing_tall: float = 72.0
## How tall the stamp stands over its label, the primary control.
@export var stamp_tall: float = 88.0
## Seconds a pressed thing takes to answer: the stamp down, the mug set down, the tile
## turned.
@export var press_time: float = 0.08
