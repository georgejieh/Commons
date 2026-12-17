class_name TableDesk
extends RefCounted
## Lays the table out as the brigade office's desk seen from above: the wooden backdrop,
## the poster under the glass (brigade notice, role line, roster), the glass, and on it the
## seats, trick, hand, ledger and controls. Pieces under the glass are added before it and
## pieces on it after, so the glass's sheen covers only the former. Positions come from DESK.

## Layout data for the desk.
const DESK: DeskTop = preload("res://data/ui/desk_top.tres")
## Size of the stage the table is laid out on.
const STAGE: Vector2 = Vector2(1920, 1080)

## The wooden backdrop around the glass.
var backdrop: DeskBackdrop = DeskBackdrop.new(DESK)
## The poster under the glass.
var poster: DeskPoster = DeskPoster.new(DESK)
## The glass over the poster.
var glass: DeskGlass = DeskGlass.new(DESK)
## Desk props that react to a click. Used by tests and the playtest walks.
var toys: Array[DeskToy] = []
## The paper strip behind the line that says what the player is.
var you_strip: PanelContainer = RoomKit.panel(
	RoomParts.STRIP, RoomShadow.Kind.NONE, TableDesk.DESK.you_inset
)
var _screen: TableScreen
## The strip's resting y position, and whether a play's score, a sheet or a chosen card
## currently hides it.
var _strip_rest: float = 0.0
var _tally_up: bool = false
var _sheet_up: bool = false
var _chosen: bool = false
var _standing: Tween = null
## The art stage the desk was last drawn at, so a stage change triggers a redraw.
var _drawn_stage: int = -1


## Adds the backdrop, the poster under the glass and the room's darkness over both. Pieces
## under the glass are added next, then lay_glass().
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


## Places the line saying what the player is, in dark ink on a paper strip under the glass
## as wide as its text.
func _lay_you(you: Label) -> void:
	var strip: PanelContainer = you_strip
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	TableDesk.place(_screen, strip, Rect2(TableDesk.left_line(), DESK.you_top, 0.0, 0.0))
	you.theme_type_variation = CommonsTheme.TITLE
	you.add_theme_color_override("font_color", ScreenKit.INK)
	strip.add_child(you)
	# The strip sits between the notice above and a lifted card below, so fit the text to that
	# room, but never below Standard.
	var face: Font = you.get_theme_font("font")
	var fits: Callable = func(font_size: int) -> bool:
		return face.get_height(font_size) <= DESK.you_room
	you.add_theme_font_size_override("font_size", TextSize.fit(28, 28, fits))
	var resize_strip: Callable = func() -> void:
		strip.reset_size()
		strip.self_modulate.a = 0.0 if you.text.is_empty() else 1.0
	you.minimum_size_changed.connect(resize_strip)
	resize_strip.call()
	_strip_rest = strip.position.y
	_screen.hand_view.marked.connect(_follow_choice)


## Registers the papers the player must read with ReadingLight, so they stay lit under the
## full-screen pass: the control labels, Menu, calendar, Quota, coupons and the ledger page.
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


## Adds the glass over everything laid so far.
func lay_glass(screen: TableScreen) -> void:
	TableDesk.place(screen, glass, DESK.glass)


## Adds what lies on the glass: the ledger, the board, the hand, the controls, the rules
## slip and the claim sheet, each at its desk position.
func lay_on(screen: TableScreen) -> void:
	# The ledger is drawn on its open page, so its margins come from the page.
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
	# Anchored at its bottom edge, so a taller prompt grows upward into empty table.
	actions.hold(DESK.actions)
	# The rules slip goes under the right seat, as wide as the seat's card, with its paper
	# ending on the right line.
	TableDesk.place(screen, screen.debuffs, TableDesk.seat_rect(Seats.RIGHT))
	screen.debuffs.position.x = TableDesk.meet_line(ArtSilhouette.of(screen.debuffs), true)
	var need: NeedPanel = screen.need_panel
	TableDesk.place(screen, need, Rect2(TableDesk.centre_x() - 262.0, 360.0, 524.0, 0.0))
	need.center = Vector2(TableDesk.centre_x(), DESK.sheet_middle)
	need.foot = DESK.hand.position.y - DESK.sheet_gap
	need.head = DESK.glass.position.y + DESK.sheet_gap


## Adds what lies over the play: the moments, sheets, menu, trick and the pieces around it.
## The card pool's parent is placed off screen.
func lay_over(screen: TableScreen, pool_parent: Control) -> void:
	TableDesk.place(screen, screen.moments, Rect2(Vector2.ZERO, STAGE))
	screen.pause.at_table = true
	screen.add_child(screen.swap_sheet)
	# The sheet rises over the ledger's bottom edge, so hide any ledger line it would cut.
	var swap: PlotSwapSheet = screen.swap_sheet
	var cover: Callable = func() -> void:
		var paper: Rect2 = swap.paper().get_global_rect() if swap.visible else Rect2()
		LedgerRules.cover(screen.ledger, paper)
	swap.visibility_changed.connect(cover)
	swap.paper().item_rect_changed.connect(cover)
	screen.ledger.sort_children.connect(cover)
	screen.add_child(screen.cheat_sheet)
	screen.cheat_sheet.set_deferred("size", STAGE)
	# The menu sits on its own layer, centred in the window over a dim that covers the whole
	# table, including Skip.
	screen.add_child(ThemedLayer.of(screen.pause, PauseMenu.LAYER))
	# The round's result is shown over every piece of the table while it waits on the player.
	screen.moments.result.reparent(screen)
	TableDesk.place(screen, pool_parent, Rect2(-4000, -4000, 0, 0))
	pool_parent.visible = false
	TableDesk.place(screen, screen.pile, TableDesk.pile_rect())
	screen.campaigns.place(screen)
	screen.debuff_beats.place(screen, screen.hand_view)
	screen.wild.place(screen)
	# The need panel, sheets and banner lie over the pile; its shadows lie under it.
	screen.move_child(screen.pile, screen.need_panel.get_index())
	var shadows: CardShadows = CardShadows.new(screen.pile)
	TableDesk.place(screen, shadows, Rect2(Vector2.ZERO, STAGE))
	screen.move_child(shadows, screen.pile.get_index())


## Updates the papers on the desk after the event queue drains: the brigade notice for the
## deal, the Cadre board and the rules slip.
func drained(screen: TableScreen, controller: RunController, arrival: bool) -> void:
	var state: RunView = controller.run
	screen.dressing.post_notice(
		BrigadeNotices.key(state.run_seed(), state.year(), state.set_index(), state.round_index())
	)
	screen.board.show_cadres(controller)
	# An empty row of slots is useless, so show the board only once a Cadre is held.
	screen.board.visible = not (arrival or state.held_cadres().is_empty())
	screen.debuffs.show_debuffs(controller)
	# Some pieces draw painted parts directly and only when asked, so when the art stage
	# (latched at the start of a round) changes, redraw the whole desk.
	if _drawn_stage != ArtStages.art_stage():
		_drawn_stage = ArtStages.art_stage()
		for item: Node in screen.find_children("*", "CanvasItem", true, false):
			(item as CanvasItem).queue_redraw()


## Hides the role line while the tally is shown, since they share a band, and restores it
## when the tally is put away.
func step_aside(tally: Control) -> void:
	_tally_up = tally.visible
	# The paper hides with its line; the line's own alpha is set too.
	_screen.you.modulate.a = 0.0 if _tally_up else 1.0
	_stand(false)


## Hides the strip while the claim sheet is up, so no half-covered strip shows beneath it,
## and moves the Glass Walls slip clear of both.
func clear_for_sheet(sheet_up: bool, beats: DebuffMoments) -> void:
	_sheet_up = sheet_up
	_stand(false)
	beats.clear_slip(_screen.you, sheet_up)


## Hides the strip while a hand card is chosen, since raised cards and their ticks would
## cross its text, and restores it when none is. The role is shown by the seat cards and
## the ledger meanwhile.
func _follow_choice() -> void:
	var is_chosen: bool = _screen.hand_view.has_chosen()
	if is_chosen != _chosen:
		_chosen = is_chosen
		_stand(true)


## Shows or hides the strip: hidden while a card is chosen or a sheet is up, transparent while
## a play's score shows. When `animate`, it fades and slides toward the hand (at once under
## reduced motion).
func _stand(animate: bool) -> void:
	UiMotion.end(_standing)
	var target_alpha: float = 0.0 if _tally_up or _chosen else 1.0
	var target_y: float = _strip_rest + (DESK.you_stand_down if _chosen else 0.0)
	var keep_visible: bool = not _sheet_up and not _chosen
	if not animate or UiMotion.reduced() or not you_strip.is_inside_tree():
		you_strip.modulate.a = target_alpha
		you_strip.position.y = target_y
		you_strip.visible = keep_visible
		return
	you_strip.visible = not _sheet_up
	var duration: float = UiMotion.PRESETS.select
	_standing = you_strip.create_tween().set_parallel(true)
	_standing.tween_property(you_strip, "modulate:a", target_alpha, duration)
	_standing.tween_property(you_strip, "position:y", target_y, duration)
	_standing.chain().tween_callback(you_strip.set_visible.bind(keep_visible))


## Returns the strip's fade tween while it plays, else null. Used by the playtest walk.
func standing() -> Tween:
	return _standing if _standing != null and _standing.is_valid() else null


## Returns a pencil lying along the ledger's gutter, its point toward the desk's near edge.
func _pencil() -> Control:
	var pencil: TextureRect = RoomKit.thing(RoomParts.PENCIL, 1.0)
	var texture_size: Vector2 = pencil.texture.get_size()
	pencil.custom_minimum_size = Vector2(
		DESK.pencil_long, DESK.pencil_long * texture_size.y / texture_size.x
	)
	pencil.size = pencil.custom_minimum_size
	pencil.pivot_offset = pencil.size / 2.0
	pencil.rotation = PI / 2.0
	var holder: Control = Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(pencil)
	pencil.position = -pencil.size / 2.0
	toys.append(DeskToy.make(pencil, ThingMotion.Kind.TAP))
	return holder


## Returns the x position of the board's centre line: the glass's middle.
static func centre_x() -> float:
	return DESK.glass.get_center().x


## Returns the x position of the board's left line, where the left seat's card and the
## papers under it start.
static func left_line() -> float:
	return DESK.glass.position.x + DESK.margin


## Returns the x position of the board's right line, where the right seat's card, the rules
## slip and the prompt slip end.
static func right_line() -> float:
	return DESK.glass.end.x - DESK.margin


## Returns the y position of the board's bottom line, where the prompt slip's paint ends,
## prompt_foot above the glass's lower bevel.
static func foot_line() -> float:
	return DESK.glass.end.y - DESK.bevel_width * 1.5 - DESK.prompt_foot


## Returns the width of each control cell in `box`: half the width right of `things_from`,
## less half the gap.
static func control_cell(box: Rect2) -> float:
	return floorf((box.size.x - DESK.things_from - DESK.thing_gap.x) / 2.0)


## Returns the x position of the middle of the controls' first cell, where Play's stamp stands.
static func stamp_column() -> float:
	var box: Rect2 = DESK.actions
	return box.position.x + DESK.things_from + TableDesk.control_cell(box) / 2.0


## Returns the x position where the Pass, Hint and Rules labels end. The arrival's Skip
## button ends there on a page with no rack (see RackLine.page_corner).
static func plates_right() -> float:
	var box: Rect2 = DESK.actions
	return box.position.x + DESK.things_from + 2.0 * TableDesk.control_cell(box) + DESK.thing_gap.x


## Returns the trick's rect on the glass, centred on the centre line.
static func pile_rect() -> Rect2:
	var pile: Vector3 = DESK.pile
	return Rect2(TableDesk.centre_x() - pile.x, pile.y, pile.x * 2.0, pile.z)


## Returns a villager seat's rect on the glass. The left card's paint starts on the left line
## and the right card's ends on the right line, so the two mirror about the centre line.
static func seat_rect(seat: int) -> Rect2:
	var x: float = TableDesk.meet_line(SeatPanel.card_paint(DESK.seat_width), seat == Seats.RIGHT)
	return Rect2(x, DESK.seat_top, DESK.seat_width, 0.0)


## Returns the x position at which a node must be placed so its paint `painted` (in the
## node's own box) meets the board's left line, or the right line if `right`. Lines are met
## by paint, not by box.
static func meet_line(painted: Rect2, right: bool) -> float:
	if right:
		return TableDesk.right_line() - painted.end.x
	return TableDesk.left_line() - painted.position.x


## Adds `node` to `screen` at `rect`.
static func place(screen: Control, node: Control, rect: Rect2) -> void:
	screen.add_child(node)
	node.position = rect.position
	node.size = rect.size
