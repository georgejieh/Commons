class_name DebuffMoments
extends Control
## Acts out the debuffs at the table from the run's events. Cards a Levy or Redistribution
## moves slide to the seat on the left (the player's face up, a villager's as face-down backs);
## a confiscated Cadre's card is struck through on the notice board; a seized plot card is held
## up on a cut-in's band and torn. A DebuffNote names the debuff behind each of the player's
## moves. Reduced motion keeps the notes and drops the flight; quiet events keep the end state.

## Emitted when a move of cards reaches its seat (or is shown as made, under reduced motion
## or when quiet); the table then moves the seats' counts.
signal landed(event: RunEvent)

## Seconds a card takes to slide to the next seat.
const FLY_TIME: float = 0.5
## Seconds between one card setting off and the next.
const FLY_STAGGER: float = 0.1
## Scale of a card at a villager's seat, which is smaller than at the player's.
const BOT_SCALE: float = 0.6
## Number of face-down backs, so that many villagers' cards can fly at once.
const BACKS: int = 4
## How far a full hand's fan reaches past the hand's box at each end.
const GLASS_REACH: float = 72.0
## Gap between the end of the line over the hand and the Glass Walls slip beside it.
const STATUS_GAP: float = 16.0

## Glass pane over the hand, shown while the villagers see it.
var glass: GlassPane = GlassPane.new()
## The seized plot card, held up on the cut-in's band and torn in two.
var torn: TornCard = TornCard.new()
## Note saying what moved to or from the player and why.
var note: DebuffNote = DebuffNote.new()
## Number of beats acted out (cards passed or a card torn), so a beat that has ended can
## still be counted.
var beats_played: int = 0
## Number of notes put up, so a walk can frame each once.
var notes_said: int = 0

var _controller: RunController
var _cards: TableCards
var _hand_view: HandView
var _pool: CardPool
var _player: EventPlayer
var _table: TableMoments
var _board: NoticeBoard
var _backs: Array[BackFan] = []
var _fliers: Array[CardView] = []
var _beat: Tween = null
## A move between villagers that already flew under the previous note; it plays as nothing.
var _ahead: RunEvent = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picture: Texture2D = CardBacks.picture(CardBacks.current())
	for _index: int in BACKS:
		# A seat's fan of one, so a back in flight is drawn as the seats' backs are.
		var back: BackFan = BackFan.new(SeatPanel.BACK_SIZE)
		back.size = SeatPanel.BACK_SIZE
		back.pivot_offset = SeatPanel.BACK_SIZE / 2.0
		back.front.texture = picture
		back.front.add_child(BackEyes.new())
		back.show_cards(1, INF)
		back.visible = false
		add_child(back)
		_backs.append(back)
	add_child(torn)
	add_child(note)


## Puts the glass over the hand, under every sheet and menu, and this layer over the
## whole screen.
func place(screen: Control, hand_view: Control) -> void:
	screen.add_child(glass)
	screen.move_child(glass, hand_view.get_index() + 1)
	# A full hand's fan leans past the hand's own box at both ends; the pane covers it all.
	glass.position = hand_view.position - Vector2(GLASS_REACH, 0)
	glass.size = hand_view.size + Vector2(GLASS_REACH * 2.0, 0)
	screen.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Connects the moments to the run's controller, the card lookup, the hand, the card pool, the
## event queue, the table's moments and the notice board, and listens to the queue.
func setup(
	controller: RunController,
	cards: TableCards,
	hand_view: HandView,
	pool: CardPool,
	player: EventPlayer,
	table: TableMoments,
	board: NoticeBoard
) -> void:
	_controller = controller
	_cards = cards
	_hand_view = hand_view
	_pool = pool
	_player = player
	_table = table
	_board = board
	player.played.connect(func(event: RunEvent) -> void: on_event(event, player.flushing))
	player.drained.connect(refresh)
	move_to_front()


## True while a beat is still acting out, for tests.
func is_playing() -> bool:
	return _beat != null and _beat.is_valid() and _beat.is_running()


## Acts out `event`; `quiet` keeps only the end state.
func on_event(event: RunEvent, quiet: bool) -> void:
	match event.type:
		RunEvent.Type.SET_STARTED, RunEvent.Type.DEALT:
			_end_beat()
			note.put_away()
			_ahead = null
			glass.set_shown(false, false)
		RunEvent.Type.CARDS_PASSED:
			_on_passed(event, quiet)
		RunEvent.Type.CADRE_CONFISCATED:
			_board.show_cadres(_controller)
			_board.strike(event.value, not quiet)
		RunEvent.Type.PLOT_SEIZED:
			if not quiet:
				_seize(event)
		RunEvent.Type.ROUND:
			if event.round_event.type == RoundEvent.Type.KITTY_TAKEN:
				glass.set_shown(_controller.table.hand_shown(), not quiet)
		RunEvent.Type.DEBUFF_LIFTED:
			refresh()


## Keeps the Glass Walls slip clear of the words of `line` over the hand, and puts it away
## while a sheet (`sheet_up`) covers its place.
func clear_slip(line: Label, sheet_up: bool) -> void:
	var font: Font = line.get_theme_font("font")
	var font_size: int = line.get_theme_font_size("font_size")
	var text_width: float = (
		font.get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	)
	glass.clear_of = line.position.x + text_width + STATUS_GAP
	glass.covered = sheet_up
	glass.place_slip()


## Sets the glass as the run holds it, once the queue has drained.
func refresh() -> void:
	glass.set_shown(_controller.table.hand_shown(), false)


## Handles cards a debuff moved. Quiet: shows the hand as far as the table has played. A move
## between villagers already flown under the previous note plays as nothing. Under reduced
## motion a move of the player's shows the hand after it with its note, and one between
## villagers shows nothing.
func _on_passed(event: RunEvent, quiet: bool) -> void:
	var involves_player: bool = DebuffMoments.touches_you(event)
	if quiet:
		_cards.show_hand()
		landed.emit(event)
	elif event == _ahead:
		_ahead = null
	elif UiMotion.reduced():
		if involves_player:
			_cards.show_hand()
			_say(event)
			_player.hold(note.remaining())
		landed.emit(event)
	else:
		_pass_cards(event, involves_player)


## Slides cards from one seat to the seat on its left: the player's and those coming to the
## player face up, any passing between villagers face down, fan to fan. A move of the player's
## puts up its note and holds the queue while it shows; a following move between villagers
## flies with it.
func _pass_cards(event: RunEvent, involves_player: bool) -> void:
	var tween: Tween = _start_beat()
	# The hand as it stood before this move, so the cards leave from their places.
	_cards.show_hand(event)
	var flight: float = _fly(tween, event)
	var landing: Array[RunEvent] = [event]
	if involves_player:
		var following: RunEvent = _player.next_event()
		if (
			following != null
			and following.type == RunEvent.Type.CARDS_PASSED
			and not touches_you(following)
		):
			_ahead = following
			landing.append(following)
			flight = maxf(flight, _fly(tween, following, event.listed().size()))
		_say(event)
	tween.chain().tween_callback(_cards.show_hand)
	tween.tween_callback(_land.bind(landing))
	tween.tween_callback(_put_away)
	_player.hold(note.remaining() if involves_player else flight)


func _land(events: Array[RunEvent]) -> void:
	for event: RunEvent in events:
		landed.emit(event)


## True when a move of cards is from the player's seat or to it.
static func touches_you(event: RunEvent) -> bool:
	return event.seat == Seats.PLAYER or event.value == Seats.PLAYER


## Sends `event`'s cards on their way in `tween`, using backs from index `first` on, and
## returns the seconds they take to land.
func _fly(tween: Tween, event: RunEvent, first: int = 0) -> float:
	var card_ids: Array[int] = event.listed()
	var from_seat: int = event.seat
	var to_seat: int = event.value
	var face_up: bool = touches_you(event)
	if from_seat == Seats.PLAYER:
		_hand_view.hide_cards(card_ids)
	for index: int in card_ids.size():
		var flier: Control = _flier(card_ids[index], face_up, first + index)
		var start: Vector2 = _seat_point(from_seat, card_ids[index]) - flier.size / 2.0
		var end: Vector2 = _seat_point(to_seat) - flier.size / 2.0
		flier.position = start - global_position
		flier.scale = Vector2.ONE * (1.0 if from_seat == Seats.PLAYER or not face_up else BOT_SCALE)
		flier.visible = true
		var delay: float = index * FLY_STAGGER
		var fly: PropertyTweener = tween.parallel().tween_property(
			flier, "position", end - global_position, FLY_TIME
		)
		fly.set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		var end_scale: float = 1.0 if to_seat == Seats.PLAYER or not face_up else BOT_SCALE
		(
			tween
			. parallel()
			. tween_property(flier, "scale", Vector2.ONE * end_scale, FLY_TIME)
			. set_delay(delay)
		)
	return FLY_TIME + maxi(card_ids.size() - 1, 0) * FLY_STAGGER


## Where a seat's cards leave from or land: a card in the player's hand, or a villager's fan.
func _seat_point(seat: int, card_id: int = -1) -> Vector2:
	return _cards.point(seat, card_id) if seat == Seats.PLAYER else _cards.fan_point(seat)


## Shows the note for a move of the player's: which debuff moved which cards, to or from whom.
func _say(event: RunEvent) -> void:
	var card_ids: Array[int] = event.listed()
	var names: PackedStringArray = []
	for card_id: int in card_ids:
		var card: CardInstance = _cards.card(card_id)
		if card != null:
			names.append(CardName.of(card))
	var from_you: bool = event.seat == Seats.PLAYER
	var key: String = "beat.%s.%s" % [event.debuff, "given" if from_you else "taken"]
	if card_ids.size() == 1 and tr(key + ".one") != key + ".one":
		key += ".one"
	var card_text: String = ", ".join(names)
	var other_name: String = _table.names().get(event.value if from_you else event.seat, "")
	note.say(tr(key).format({"card": card_text, "cards": card_text, "name": other_name}))
	notes_said += 1
	move_child(note, -1)


## The note's words while it shows, for tests.
func note_text() -> String:
	return note.shown_text()


## The IDs of the face-up cards in flight now, for tests.
func flying_ids() -> Array[int]:
	var ids: Array[int] = []
	for view: CardView in _fliers:
		if view.visible:
			ids.append(view.card_id)
	return ids


## A face from the pool, or a face-down back for a card the player may not see.
func _flier(card_id: int, face_up: bool, index: int) -> Control:
	if not face_up:
		return _backs[index % _backs.size()]
	var card: CardInstance = _cards.card(card_id)
	var view: CardView = _pool.acquire() if card != null else null
	if view == null:
		return _backs[index % _backs.size()]
	_fliers.append(view)
	view.reparent(self, false)
	view.bind(card)
	view.pivot_offset = view.size / 2.0
	return view


## Holds up the seized plot card on a cut-in's band, where a face would be, and tears it.
func _seize(event: RunEvent) -> void:
	var parts: PackedStringArray = event.text.split(",")
	if parts.size() < 2:
		return
	var card: CardInstance = CardInstance.new(
		event.value, parts[0].to_int(), parts[1].to_int(), CardInstance.Origin.PLOT
	)
	var sub: String = tr("callout.plot_seized.sub").format({"card": CardName.of(card)})
	# The card is held up on the band left of the words, where a face would be.
	var callout: Callout = _table.callout
	var shout_seconds: float = callout.shout(
		tr("callout.plot_seized"),
		Callout.Tier.CUT_IN,
		ScreenKit.LOSS,
		sub,
		null,
		true,
		torn.held_size()
	)
	beats_played += 1
	_player.hold(torn.tear(card, callout.held_place(), callout.held_scale(), shout_seconds))


func _start_beat() -> Tween:
	_end_beat()
	beats_played += 1
	_beat = create_tween()
	return _beat


func _end_beat() -> void:
	UiMotion.end(_beat)
	_beat = null
	_put_away()


func _put_away() -> void:
	for back: BackFan in _backs:
		back.visible = false
	for view: CardView in _fliers:
		_pool.release(view)
	_fliers.clear()
