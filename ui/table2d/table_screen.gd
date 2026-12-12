class_name TableScreen
extends Control
## The 2D table (ADR 0017), the brigade office's desk seen from above (ADR 0046): the rack
## along its far edge, the poster under the desk glass, the two villagers' places on the
## glass along its top with the trick between them, the ledger on the wood at the right and
## your hand along the near edge, with the controls at your right hand. Under the left seat
## are the Campaigns, under the right one the rules slip (ADR 0034, rules 6 to 10). It
## renders the run's events one step apart and sends commands; it never changes the run.

## Every card view the table draws, made once and reused.
var pool: CardPool = CardPool.new()
## Plays the run's events one step apart.
var player: EventPlayer = EventPlayer.new()
## The villagers' registration cards along the glass's top.
var seat_row: TableSeatRow = TableSeatRow.new()
## Each villager's card by seat: portrait, name, role, cards left and speech.
var seats: Dictionary[int, SeatPanel] = seat_row.seats
## The bar across the top: where the run is, the Quota and the meters.
var hud: TableHud = TableHud.new()
## The trick in the middle of the table.
var pile: TrickPile = TrickPile.new()
## The player's hand, fanned along the bottom.
var hand_view: HandView = HandView.new()
## The round's scoreboard, set into the right rail.
var ledger: Ledger = Ledger.new()
## The player's Cadres, pinned between the seats once one is held.
var board: NoticeBoard = NoticeBoard.new()
## The rules slip under the right seat: the rules in force this round.
var debuffs: DebuffStrip = DebuffStrip.new()
## The column of the player's buttons: bid, play, pass, hint and sort.
var actions: ActionBar = ActionBar.new()
## The sheet the player declares their need on.
var need_panel: NeedPanel = NeedPanel.new()
## The rules card, every hand type with its Rate.
var cheat_sheet: CheatSheet = CheatSheet.new()
## The line over the hand that says the player's role.
var you: Label = Label.new()
## How the table's pieces move, and whether they move at all.
var motion: TableMotion = TableMotion.new()
## The menu over the table.
var pause: PauseMenu = PauseMenu.new()
## The deck sheet over the table, opened from the menu or its key.
var deck: DeckSheet = null
## What the villagers say at the table.
var speech: TableSpeech = TableSpeech.new()
## The board's dread drawn over the room.
var dread: DreadLayers = DreadLayers.new()
## The dread's set dressing: notices and marks on the room.
var dressing: DreadDressing = DreadDressing.new()
## The poster under the glass, which the corruption stages wear.
var surface: TextureRect
## The desk: its wood, the poster under its glass and the glass.
var desk: TableDesk = TableDesk.new()
## The beats, banners and tallies that act the run out over the play.
var moments: TableMoments = TableMoments.new()
## The player's Campaigns: the tray and its moments.
var campaigns: TableCampaigns = TableCampaigns.new()
## The debuffs acted out at the table.
var debuff_beats: DebuffMoments = DebuffMoments.new()
## What a deal shows before the bid.
var deal_beats: DealMoments = DealMoments.new()
## What the arrival's slip points at on the table (ADR 0026).
var tutorial: TableTutorial = TableTutorial.new()
## The wild ranks at the table: the call-out, the strip and the picker.
var wild: TableWild = TableWild.new()
## The two side columns under the seats, laid out to fit (ADR 0034).
var columns: TableColumns = TableColumns.new()
## Sitting out a trick, and its pace.
var sit_out: SitOut = SitOut.new()
## The private-plot swap, a sheet over the table (ADR 0038).
var swap_sheet: PlotSwapSheet = PlotSwapSheet.new()
## The frame round the villager whose turn it is.
var turn: TurnMark = TurnMark.new()
var _app: App
var _controller: RunController
var _hand: HandModel
var _pool_parent: Control = Control.new()
var _replaying: bool = false
var _atmosphere: TableAtmosphere = TableAtmosphere.new()
var _landlord: int = Seats.NONE
var _keys: TableInput = TableInput.new()
var _commands: TableCommands = TableCommands.new()
var _resize: TableResize = TableResize.new()
var _close: RoundClose = RoundClose.new()
var _kept: KeptSeatCall = KeptSeatCall.new()
var _cards: TableCards


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_atmosphere.name = "Atmosphere"
	surface = desk.poster.surface
	desk.lay_under(self, _atmosphere)
	desk.lay_glass(self)
	desk.lay_on(self)
	desk.lay_over(self, _pool_parent)


## Takes the app's run and hand, wires the table to them and their events, and replays the Set so
## far without motion.
func open(app: App) -> void:
	_app = app
	_controller = app.controller
	_hand = app.hand
	_wire_play(app)
	_wire_moments(app)
	_wire_menus(app)
	_replay_set()


## The event queue, the motion, the seats, the hand and the commands, wired to the run.
func _wire_play(app: App) -> void:
	pool.fill(_pool_parent)
	add_child(player)
	add_child(motion)
	player.motion = motion
	motion.setup(self, UiMotion.reduced())
	Settings.changed.connect(_on_setting)
	pile.setup(pool, _pool_parent, motion)
	hand_view.motion = motion
	seat_row.build(self, app, player)
	_cards = TableCards.new(_controller, _hand, hand_view, seats, player)
	add_child(turn)
	# Under the seats: the glow stands out round a sheet and never over its border.
	move_child(turn, mini(seats[Seats.RIGHT].get_index(), seats[Seats.LEFT].get_index()))
	turn.setup(seats, player, _controller)
	# The moments layer lies over everything, seats included, so a takeover dims it all.
	move_child(moments, -1)
	speech.setup(seats, app, player)
	board.setup(_controller.figures.cadre_slots(), board.size)
	# Wang's slip stands where the board is through the arrival, which holds no Cadre.
	board.visible = not app.arrival.is_running()
	need_panel.setup(
		_controller.figures.base_need(), app.need_cap(), _controller.figures.lie_cost()
	)
	hand_view.setup(_hand, pool)
	var prompts: Array[String] = PromptLines.every(_controller, false)
	prompts.append_array(PromptLines.every(_controller, true))
	actions.size_prompt(prompts)
	_commands.setup(_controller, _hand, hand_view, actions, need_panel, player)
	_commands.open_rules = cheat_sheet.toggle.bind(_controller)
	cheat_sheet.opens_from = actions.rules
	cheat_sheet.visibility_changed.connect(
		func() -> void: actions.rules.hold(ThingMotion.Kind.BOOKLET, cheat_sheet.visible)
	)
	_commands.gate = app.arrival.attempt
	tutorial.setup(app, actions, hand_view, need_panel, cheat_sheet, pause, dressing)
	tutorial.hud = hud
	tutorial.seat = seats[Seats.RIGHT]
	tutorial.watch(pile, player)
	player.played.connect(_on_event)
	player.winding.connect(_on_winding)
	player.drained.connect(_on_drained)
	_controller.event_emitted.connect(player.push)


## The ledger, the moments and the pieces that act the run's events out.
func _wire_moments(app: App) -> void:
	var names: Dictionary[int, String] = seat_row.names(app)
	ledger.setup(names)
	_commands.set_names(names)
	var faces: Dictionary[int, Texture2D] = seat_row.faces(app)
	moments.setup(ledger, pile, motion, player, seats, names, faces)
	moments.tally.visibility_changed.connect(desk.step_aside.bind(moments.tally))
	_kept.setup(player, moments.callout, names, faces)
	swap_sheet.setup(app, pool)
	moments.hud = hud
	moments.controller = _controller
	moments.sequence.attach(board, debuffs, _controller)
	add_child(_close)
	_close.setup(player, pile, moments, hand_view, _cards)
	campaigns.setup(_controller, _hand, hand_view, actions, _commands, player, moments)
	campaigns.attach(pool, debuffs, _cards)
	columns.setup(seats, campaigns.tray, dressing, debuffs, actions)
	sit_out.setup(_controller, actions, _commands, player, app.arrival.is_running)
	sit_out.pace_changed.connect(_set_pace)
	debuff_beats.setup(_controller, _cards, hand_view, pool, player, moments, board)
	debuff_beats.landed.connect(seat_row.count_passed)
	deal_beats.place(self, moments)
	deal_beats.setup(_controller, pile, hand_view, player)


## The pace, the menu, the deck sheet, the keys and the dread.
func _wire_menus(app: App) -> void:
	_set_pace()
	hud.menu.pressed.connect(_open_pause)
	hud.menu.pressed.connect(hud.menu.play.bind(ThingMotion.Kind.KEYS))
	deck = TableDeck.attach(self, pause, _controller, player)
	pause.resumed.connect(func() -> void: player.set_process(true))
	# The events wait behind the books' notice until it is acknowledged (ADR 0022).
	app.notice.hold(player)
	pause.wire(app)
	_resize.setup(self, app, pause)
	_keys.setup(pause, cheat_sheet, actions, hand_view, _controller, _open_pause, _open_deck)
	_keys.tray = campaigns.tray
	wild.setup(hand_view, pile, debuffs, moments, player, _commands, _keys)
	_setup_dread(app)


## Joining mid-Set replays what already happened silently, without banners; a deal made
## before the table opened may then play what it sets aside (DealMoments).
func _replay_set() -> void:
	_replaying = true
	_still(true)
	for event: RunEvent in _controller.set_events():
		player.push(event)
	player.flush()
	_still(false)
	_replaying = false
	deal_beats.after_replay()
	_kept.after_replay(_controller.awaiting() == RunController.AWAIT_SWAP)
	hud.sync(_controller.run, _controller.figures.target())


## Plays every queued event at once, skipping the pacing.
func skip_events() -> void:
	speech.hurrying = true
	_still(true)
	player.flush()
	_still(false)
	speech.skip_all()


## While the queue is played at once, nothing moves: cards land where they lie and a
## won trick is cleared, not swept, so no tween outlives the catch-up and clears a
## later play.
func _still(on: bool) -> void:
	motion.set_still(on or UiMotion.reduced())


## Sorts the hand by mode, as when the table is built again and the player's sort is kept.
func keep_sort(mode: HandView.Sort) -> void:
	_commands.set_sort(mode)


func _open_pause() -> void:
	player.set_process(false)
	pause.open()


## The deck sheet over the table, its events held until it is closed, as from the menu.
func _open_deck() -> void:
	player.set_process(false)
	deck.open_deck()


## An arrow while a thing on the desk holds the focus gives the arrow back to the hand's
## cursor (ADR 0046): the things take the focus from Tab, never the arrows from the hand.
func _input(event: InputEvent) -> void:
	TableInput.arrows_to_hand(event, actions)


## Keyboard and gamepad go through TableInput.
func _unhandled_input(event: InputEvent) -> void:
	if _keys.handle(event):
		get_viewport().set_input_as_handled()


## Dread reads the run at round boundaries, and starts settled when the table opens.
func _setup_dread(app: App) -> void:
	var panels: Array[SeatPanel] = []
	panels.assign(seats.values())
	dread.setup_table(app.post.material(), _atmosphere, dressing, panels, surface, hand_view)
	desk.light_reading(self, app.post.material())
	speech.dread = dread
	dread.refresh(_controller.run, true)


func _exit_tree() -> void:
	dread.clear()
	if _controller != null and _controller.event_emitted.is_connected(player.push):
		_controller.event_emitted.disconnect(player.push)


func _on_event(event: RunEvent) -> void:
	# Rejoining replays the Set silently: nothing is said or played twice.
	if not _replaying:
		TableSounds.play(event, _landlord, _controller)
	speech.on_event(event, _replaying)
	# Campaigns first, so a forced pass is tagged as one when its pass arrives.
	campaigns.on_event(event, _replaying or player.flushing)
	moments.on_event(event, _replaying or player.flushing)
	wild.on_event(event, _replaying or player.flushing)
	_resize.on_event(event)
	match event.type:
		RunEvent.Type.ROUND:
			_on_round_event(event.round_event)
		RunEvent.Type.ROUND_SCORED:
			ledger.set_final(event.seat, event.amount)
			dread.refresh(_controller.run)
		RunEvent.Type.SET_STARTED, RunEvent.Type.DEALT:
			_new_deal()
			dread.refresh(_controller.run)
		RunEvent.Type.SET_ENDED, RunEvent.Type.METER_CHANGED:
			dread.refresh(_controller.run)
		RunEvent.Type.LANDLORD_CHOSEN:
			_landlord = event.seat
			dread.refresh(_controller.run, false, event.seat)
		RunEvent.Type.CADRE_FIRED:
			if not (_replaying or player.flushing):
				board.fired(_controller, event.text, event.value)
	_refresh_status()


func _on_round_event(event: RoundEvent) -> void:
	_cards.on_round(pile, event)
	match event.type:
		RoundEvent.Type.ROUND_STARTED:
			# A kept seat is never bid for again, so the round itself names the landlord.
			_landlord = event.seat
			ledger.start_round(event.seat)
			seat_row.show_roles(event.seat)
			_show_you(event.seat)
		RoundEvent.Type.KITTY_TAKEN:
			seat_row.count_cards(event.seat, event.card_ids.size())
		RoundEvent.Type.PLAYED:
			seat_row.count_cards(event.seat, -event.cards.size())
			if event.seat == Seats.PLAYER:
				_close.own_play(event)
			if event.pattern.type == Pattern.Type.BOMB or event.pattern.type == Pattern.Type.ROCKET:
				motion.impact()
			ledger.set_pending(DirectiveSheet.type_name(event.pattern.type))
		RoundEvent.Type.TRICK_WON:
			# A replayed or skipped trick is cleared at once: a sweep still running would
			# clear the plays that come after it.
			if _replaying or player.flushing:
				pile.clear()
			else:
				pile.sweep(_cards.point(event.seat))


## A fresh deal wipes the last round off the table: lanes, ledger, speech, the
## round's banner and the landlord tag, and every villager back to a full hand. Your
## new hand rises in now, not after the bots' first plays.
func _new_deal() -> void:
	pile.clear()
	ledger.clear_rows()
	_landlord = Seats.NONE
	speech.skip_all()
	seat_row.deal()
	_cards.show_hand()
	hand_view.deal_in()


func _on_drained() -> void:
	_show_you(seat_row.refresh(_controller, moments))
	_refresh_status()
	var state: RunView = _controller.run
	hud.sync(state, _controller.figures.target())
	desk.drained(self, _controller, _app.arrival.is_running())
	var awaiting: int = _controller.awaiting()
	actions.show_bidding(awaiting == RunController.AWAIT_BID)
	need_panel.visible = awaiting == RunController.AWAIT_NEED
	desk.clear_for_sheet(need_panel.visible, debuff_beats)
	if awaiting == RunController.AWAIT_NEED:
		need_panel.ask(
			state.commons_pool(),
			_app.seat_name(Seats.teammate(Seats.PLAYER, _landlord)),
			_controller.figures.audit_chance()
		)
	_cards.show_hand()
	campaigns.refresh()
	_commands.refresh()
	columns.fit()
	tutorial.settled(awaiting)
	_resize.drained(awaiting)
	if awaiting == RunController.AWAIT_SET_OVER or awaiting == RunController.AWAIT_RUN_OVER:
		_app.show_screen(ScreenId.SET_SUMMARY, true)
	elif awaiting == RunController.AWAIT_SWAP:
		# The plot swap is a sheet over the table, opened once the queue is empty (ADR 0038).
		swap_sheet.open()


func _on_setting(key: String) -> void:
	if TablePace.on_setting(key, motion):
		_set_pace()


func _set_pace() -> void:
	TablePace.apply(player, motion, moments, sit_out, _app.motion_step())


func _on_winding(event: RunEvent) -> void:
	var seat: int = event.round_event.seat
	if not _replaying and seats.has(seat):
		motion.wind_up(seats[seat], player.wind)


## The line over your hand says your role, from the moment the round starts.
func _show_you(landlord: int) -> void:
	var role: String = "landlord" if landlord == Seats.PLAYER else "peasant"
	you.text = tr("table.you." + ("bidding" if landlord == Seats.NONE else role))
	desk.clear_for_sheet(need_panel.visible, debuff_beats)


func _refresh_status() -> void:
	var state: RunView = _controller.run
	hud.show_state(state, _app.max_rounds())
	ledger.show_books(state, _controller.figures.target())
