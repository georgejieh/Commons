class_name TableDesk
extends RefCounted
## Lays the table out as the brigade office's desk seen from above (ADR 0046): the wood
## and its rack, the poster pressed under the glass with what the office tells the player
## (the brigade notice, the line that says what they are, the roster), the glass, and on
## it what is in play: the seats, the trick, the hand, the ledger and the controls. What
## is under the glass is drawn before the glass and what is on it after, so the glass's
## sheen passes over the one and never the other. Numbers are DESK's.

## Where things are on the desk.
const DESK: DeskTop = preload("res://data/ui/desk_top.tres")
## The stage the table is laid out on.
const STAGE: Vector2 = Vector2(1920, 1080)

## The wood round the glass.
var backdrop: DeskBackdrop = DeskBackdrop.new(DESK)
## The poster under the glass.
var poster: DeskPoster = DeskPoster.new(DESK)
## The glass over the poster.
var glass: DeskGlass = DeskGlass.new(DESK)
## The loose things on the desk that answer a touch, for tests and the walks.
var toys: Array[DeskToy] = []
## The strip of paper the line that says what the player is lies on.
var you_strip: PanelContainer = RoomKit.panel(
	RoomParts.STRIP, RoomShadow.Kind.NONE, TableDesk.DESK.you_inset
)
var _screen: TableScreen
## Where the strip rests, and whether a play's score, a sheet or a chosen card has it
## stand down now.
var _strip_rest: float = 0.0
var _tally_up: bool = false
var _sheet_up: bool = false
var _chosen: bool = false
var _standing: Tween = null
## The art stage the desk was last drawn at, so a stage change draws it again.
var _drawn_stage: int = -1


## The desk, the poster under the glass and the room's dark over both: the pieces under
## the glass go on next, then lay_glass().
func lay_under(screen: TableScreen, atmosphere: Control) -> void:
	screen.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	TableDesk.place(screen, poster, DESK.glass)
	screen.add_child(atmosphere)
	atmosphere.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(screen.dressing)
	screen.add_child(screen.dread)
	screen.dressing.lay_on(poster, DESK.glass)
	_screen = screen
	_lay_you(screen.you)


## The line that says what the player is, in dark ink on its strip of paper under the
## glass, as long as its words.
func _lay_you(you: Label) -> void:
	var strip: PanelContainer = you_strip
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	TableDesk.place(_screen, strip, Rect2(TableDesk.left_line(), DESK.you_top, 0.0, 0.0))
	you.theme_type_variation = CommonsTheme.TITLE
	you.add_theme_color_override("font_color", ScreenKit.INK)
	strip.add_child(you)
	# The strip stands between the notice over it and a lifted card under it: its type fits
	# that room, never under Standard.
	var face: Font = you.get_theme_font("font")
	var fits: Callable = func(type: int) -> bool: return face.get_height(type) <= DESK.you_room
	you.add_theme_font_size_override("font_size", TextSize.fit(28, 28, fits))
	var fit: Callable = func() -> void:
		strip.reset_size()
		strip.self_modulate.a = 0.0 if you.text.is_empty() else 1.0
	you.minimum_size_changed.connect(fit)
	fit.call()
	_strip_rest = strip.position.y
	_screen.hand_view.marked.connect(_follow_choice)


## The papers whose words the player must read keep their light under the full-screen pass
## (ReadingLight): every control's label, Menu's, the calendar, the Quota, the coupons and
## the ledger's page.
func light_reading(screen: TableScreen, post: ShaderMaterial) -> void:
	var reading: ReadingLight = ReadingLight.new(post)
	var actions: ActionBar = screen.actions
	var hud: TableHud = screen.hud
	(
		reading
		. papers
		. assign(
			[
				actions.play,
				actions.pass_turn,
				actions.sit_out,
				actions.hint,
				actions.sort,
				actions.rules,
				actions.call_landlord,
				actions.decline,
				actions.play_on,
				hud.menu,
				hud.status.get_parent(),
				hud.quota,
				hud.coupons.get_parent(),
				screen.ledger.get_parent(),
			]
		)
	)
	screen.add_child(reading)


## The glass over everything laid so far.
func lay_glass(screen: TableScreen) -> void:
	TableDesk.place(screen, glass, DESK.glass)


## What lies on the glass: the rack, the ledger, the board, the hand, the controls, the
## rules slip and the claim sheet, each where the desk keeps it.
func lay_on(screen: TableScreen) -> void:
	# The ledger is written on its open page, so its margins come from the page.
	var ledger_paper: PanelContainer = RoomKit.panel(
		RoomParts.LEDGER_PAGE, RoomShadow.Kind.STANDS, DESK.ledger_inset
	)
	ledger_paper.theme_type_variation = CommonsTheme.SHEET
	ledger_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	TableDesk.place(screen, ledger_paper, DESK.ledger)
	ledger_paper.add_child(screen.ledger)
	screen.ledger.room = DESK.ledger.size.y - DESK.ledger_inset.y - DESK.ledger_inset.w
	TableDesk.place(screen, _pencil(), Rect2(DESK.ledger.position + DESK.pencil_at, Vector2.ZERO))
	TableDesk.place(screen, screen.hud, Rect2(0.0, 0.0, 1920.0, DESK.glass.position.y))
	var board: Rect2 = DESK.board
	board.position.x = TableDesk.centre_x() - board.size.x / 2.0
	TableDesk.place(screen, CardShadows.new(screen.board), Rect2(Vector2.ZERO, STAGE))
	TableDesk.place(screen, screen.board, board)
	TableDesk.place(screen, CardShadows.new(screen.hand_view), Rect2(Vector2.ZERO, STAGE))
	TableDesk.place(screen, screen.hand_view, DESK.hand)
	var actions: ActionBar = screen.actions
	TableDesk.place(screen, actions, DESK.actions)
	# Held at its foot: a taller prompt grows up into the empty table, never down.
	actions.hold(DESK.actions)
	# The rules slip under the right seat, as wide as the seat's card over it, its paper
	# ending on the right line.
	TableDesk.place(screen, screen.debuffs, TableDesk.seat_rect(Seats.RIGHT))
	screen.debuffs.position.x = TableDesk.meet_line(ArtSilhouette.of(screen.debuffs), true)
	var need: NeedPanel = screen.need_panel
	TableDesk.place(screen, need, Rect2(TableDesk.centre_x() - 262.0, 360.0, 524.0, 0.0))
	need.center = Vector2(TableDesk.centre_x(), DESK.sheet_middle)
	need.foot = DESK.hand.position.y - DESK.sheet_gap
	need.head = DESK.glass.position.y + DESK.sheet_gap


## What lies over the play: the moments, the sheets and the menu, the trick and the pieces
## placed around it. The card pool's parent stays off screen.
func lay_over(screen: TableScreen, pool_parent: Control) -> void:
	TableDesk.place(screen, screen.moments, Rect2(Vector2.ZERO, STAGE))
	screen.pause.at_table = true
	screen.add_child(screen.swap_sheet)
	# The sheet comes up over the ledger's foot: a line it cuts shows not at all (fix 17).
	var swap: PlotSwapSheet = screen.swap_sheet
	var cover: Callable = func() -> void:
		var paper: Rect2 = swap.paper().get_global_rect() if swap.visible else Rect2()
		LedgerRules.cover(screen.ledger, paper)
	swap.visibility_changed.connect(cover)
	swap.paper().item_rect_changed.connect(cover)
	screen.ledger.sort_children.connect(cover)
	screen.add_child(screen.cheat_sheet)
	screen.cheat_sheet.set_deferred("size", STAGE)
	# The menu stands on its own layer, as the app's does: centred in the window over a dim
	# that covers all of it, Skip and the rest of the table with it.
	screen.add_child(ThemedLayer.of(screen.pause, PauseMenu.LAYER))
	# The round's result stands over every piece of the table while it waits on the player.
	screen.moments.result.reparent(screen)
	TableDesk.place(screen, pool_parent, Rect2(-4000, -4000, 0, 0))
	pool_parent.visible = false
	TableDesk.place(screen, screen.pile, TableDesk.pile_rect())
	screen.campaigns.place(screen)
	screen.debuff_beats.place(screen, screen.hand_view)
	screen.wild.place(screen)
	# The need panel, sheets and banner all lie over the pile, and its shadows under it.
	screen.move_child(screen.pile, screen.need_panel.get_index())
	var shadows: CardShadows = CardShadows.new(screen.pile)
	TableDesk.place(screen, shadows, Rect2(Vector2.ZERO, STAGE))
	screen.move_child(shadows, screen.pile.get_index())


## The papers on the desk as the run stands once the queue has drained: the brigade's
## notice for the deal, the Cadre board and the rules slip.
func drained(screen: TableScreen, controller: RunController, arrival: bool) -> void:
	var state: RunView = controller.run
	screen.dressing.post_notice(
		BrigadeNotices.key(state.run_seed(), state.year(), state.set_index(), state.round_index())
	)
	screen.board.show_cadres(controller)
	# A row of empty slots says nothing: the board stands once a Cadre is held.
	screen.board.visible = not (arrival or state.held_cadres().is_empty())
	screen.debuffs.show_debuffs(controller)
	# Some pieces draw painted parts straight to their canvas and only when asked: the stage,
	# latched at a round's start, is drawn anew over the whole desk when it changes.
	if _drawn_stage != ArtStages.art_stage():
		_drawn_stage = ArtStages.art_stage()
		for item: Node in screen.find_children("*", "CanvasItem", true, false):
			(item as CanvasItem).queue_redraw()


## The tally's band is the strip's too: the line that says what the player is steps
## aside while a play's score is shown, its role told by then, and is back when the tally
## is put away.
func step_aside(tally: Control) -> void:
	_tally_up = tally.visible
	# The paper goes with its line; the line's own alpha says it stepped aside too.
	_screen.you.modulate.a = 0.0 if _tally_up else 1.0
	_stand(false)


## The claim sheet lies over the strip, and half a strip showing under a sheet reads as a
## fault: the strip is put away while the sheet is up, and the Glass Walls slip keeps
## clear of both.
func clear_for_sheet(sheet_up: bool, beats: DebuffMoments) -> void:
	_sheet_up = sheet_up
	_stand(false)
	beats.clear_slip(_screen.you, sheet_up)


## While a card of the hand is chosen the strip stands down, since the raised cards and
## their ticks would cross its words; when none is, it is back (ADR 0046). The role is told
## by the seat cards and the ledger meanwhile. Only a chosen card does this.
func _follow_choice() -> void:
	var chosen: bool = _screen.hand_view.has_chosen()
	if chosen != _chosen:
		_chosen = chosen
		_stand(true)


## The strip as the table's moment wants it: gone while a card is chosen or a sheet is up,
## clear while a play's score shows. Standing down or back it fades with a slide toward the
## hand at the choosing's pace, and at once under reduced motion; it takes no clicks.
func _stand(animate: bool) -> void:
	UiMotion.end(_standing)
	var shown: float = 0.0 if _tally_up or _chosen else 1.0
	var at: float = _strip_rest + (DESK.you_stand_down if _chosen else 0.0)
	var kept: bool = not _sheet_up and not _chosen
	if not animate or UiMotion.reduced() or not you_strip.is_inside_tree():
		you_strip.modulate.a = shown
		you_strip.position.y = at
		you_strip.visible = kept
		return
	you_strip.visible = not _sheet_up
	var time: float = UiMotion.PRESETS.select
	_standing = you_strip.create_tween().set_parallel(true)
	_standing.tween_property(you_strip, "modulate:a", shown, time)
	_standing.tween_property(you_strip, "position:y", at, time)
	_standing.chain().tween_callback(you_strip.set_visible.bind(kept))


## The strip's standing down or coming back while it plays, else null; for the walk's
## frames.
func standing() -> Tween:
	return _standing if _standing != null and _standing.is_valid() else null


## The pencil lying down the ledger's gutter, its point toward the desk's near edge.
func _pencil() -> Control:
	var pencil: TextureRect = RoomKit.thing(RoomParts.PENCIL, 1.0)
	var shape: Vector2 = pencil.texture.get_size()
	pencil.custom_minimum_size = Vector2(DESK.pencil_long, DESK.pencil_long * shape.y / shape.x)
	pencil.size = pencil.custom_minimum_size
	pencil.pivot_offset = pencil.size / 2.0
	pencil.rotation = PI / 2.0
	var holder: Control = Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(pencil)
	pencil.position = -pencil.size / 2.0
	toys.append(DeskToy.make(pencil, ThingMotion.Kind.TAP))
	return holder


## The board's centre line across: the glass's own middle (ADR 0046).
static func centre_x() -> float:
	return DESK.glass.get_center().x


## The board's left line: the left seat's card and the papers under it start on it.
static func left_line() -> float:
	return DESK.glass.position.x + DESK.margin


## The board's right line: the right seat's card, the rules slip and the prompt's slip end
## on it.
static func right_line() -> float:
	return DESK.glass.end.x - DESK.margin


## The board's foot line: the prompt's slip's paint ends on it, prompt_foot clear of the
## glass's lit lower bevel.
static func foot_line() -> float:
	return DESK.glass.end.y - DESK.bevel_width * 1.5 - DESK.prompt_foot


## How wide each place among the controls stands in a box of box's width: half the room
## right of where the things start, less half their gap.
static func control_cell(box: Rect2) -> float:
	return floorf((box.size.x - DESK.things_from - DESK.thing_gap.x) / 2.0)


## Where the controls' labels end at the right, Pass's, Hint's and Rules': the arrival's
## Skip ends there on a page with no rack (RackLine.page_corner).
static func plates_right() -> float:
	var box: Rect2 = DESK.actions
	return box.position.x + DESK.things_from + 2.0 * TableDesk.control_cell(box) + DESK.thing_gap.x


## The trick's box on the glass, about the centre line.
static func pile_rect() -> Rect2:
	var pile: Vector3 = DESK.pile
	return Rect2(TableDesk.centre_x() - pile.x, pile.y, pile.x * 2.0, pile.z)


## A villager's place on the glass: the left card's paint starting on the board's left
## line, the right one's ending on its right line, so the two mirror about the centre line.
static func seat_rect(seat: int) -> Rect2:
	var x: float = TableDesk.meet_line(SeatPanel.card_paint(DESK.seat_width), seat == Seats.RIGHT)
	return Rect2(x, DESK.seat_top, DESK.seat_width, 0.0)


## Where a thing's box stands across for its paint, at painted in its own box, to meet the
## board's line: its left edge on the left line, or with right its right edge on the right
## line. The lines are met by paint, not by boxes (ADR 0046).
static func meet_line(painted: Rect2, right: bool) -> float:
	if right:
		return TableDesk.right_line() - painted.end.x
	return TableDesk.left_line() - painted.position.x


## Adds node to screen at rect.
static func place(screen: Control, node: Control, rect: Rect2) -> void:
	screen.add_child(node)
	node.position = rect.position
	node.size = rect.size
