class_name DebuffMoments
extends Control
## The debuffs of ADR 0023 acted out at the table, from the run's events, each as a local
## beat (art/STYLE.md, Motion): cards a Levy or Redistribution moves slide to the seat on
## the left, the player's own face up and a villager's face down, drawn as the backs in the
## seats' fans are; a confiscated Cadre's card is struck through and stamped on the notice
## board; a seized plot card is held up on a cut-in's band beside its words and torn in two
## there. A note (DebuffNote) says which debuff moved each of the player's cards and where,
## and stands long enough to read; a move between two villagers flies under the note before
## it and takes no time of its own. A card is drawn in one place throughout
## (TableCards.show_hand). Glass Walls lays its glass over the hand while it is in force.
## Reduced motion keeps the notes and drops the flight; quiet events, from a replay or a
## skip, leave only the end state. It listens to the table's event player itself, after the
## table has rendered each event.

## A move of cards has reached its seat (or, under reduced motion or when quiet, is shown
## as made): the table moves the seats' counts then, as the hand is put right.
signal landed(event: RunEvent)

## Seconds a card takes to slide to the next seat.
const FLY_TIME: float = 0.5
## Seconds between one card setting off and the next.
const FLY_STAGGER: float = 0.1
## The scale of a card at a villager's seat, which is smaller than at the player's.
const BOT_SCALE: float = 0.6
## How many face-down backs are made, so that many villager's cards can fly at once.
const BACKS: int = 4
## How far a full hand's fan reaches past the hand's box at each end.
const GLASS_REACH: float = 72.0
## Between the end of the line over the hand and the Glass Walls slip beside it.
const STATUS_GAP: float = 16.0

## Over the hand, while the villagers see it.
var glass: GlassPane = GlassPane.new()
## The seized plot card, held up on the cut-in's band and torn in two.
var torn: TornCard = TornCard.new()
## What moved to or from the player and why.
var note: DebuffNote = DebuffNote.new()
## Beats acted out so far, cards passed or a card torn, so a beat that has already ended
## can still be counted.
var beats_played: int = 0
## Notes put up so far, so a walk can frame each once.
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
## A move between villagers already flown under the note before it, which plays as nothing.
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


## Puts the glass just over the hand, under every sheet and menu, and this layer over the
## whole screen.
func place(screen: Control, hand_view: Control) -> void:
	screen.add_child(glass)
	screen.move_child(glass, hand_view.get_index() + 1)
	# A full hand's fan leans past the hand's own box at both ends: the pane covers it all.
	glass.position = hand_view.position - Vector2(GLASS_REACH, 0)
	glass.size = hand_view.size + Vector2(GLASS_REACH * 2.0, 0)
	screen.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Wires the moments to the run's controller, the card lookup, the hand, the card pool, the event
## queue, the table's moments and the notice board, and listens to the queue.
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


## Acts out event. quiet keeps the end state and drops the show.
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


## Keeps the Glass Walls slip clear of the words of the line over the hand, and puts it
## away while a sheet lies over its place.
func clear_slip(line: Label, sheet_up: bool) -> void:
	var face: Font = line.get_theme_font("font")
	var type: int = line.get_theme_font_size("font_size")
	var words: float = face.get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, type).x
	glass.clear_of = line.position.x + words + STATUS_GAP
	glass.covered = sheet_up
	glass.place_slip()


## Once the queue has drained: the glass and the notice board as the run holds them.
func refresh() -> void:
	glass.set_shown(_controller.table.hand_shown(), false)


## Cards a debuff moved. A quiet one shows the hand as far as the table has played; a move
## between villagers flown under the note before it plays as nothing; under reduced motion
## a move of the player's shows the hand after it with its note, and one between villagers
## shows nothing.
func _on_passed(event: RunEvent, quiet: bool) -> void:
	var yours: bool = DebuffMoments.touches_you(event)
	if quiet:
		_cards.show_hand()
		landed.emit(event)
	elif event == _ahead:
		_ahead = null
	elif UiMotion.reduced():
		if yours:
			_cards.show_hand()
			_say(event)
			_player.hold(note.remaining())
		landed.emit(event)
	else:
		_pass_cards(event, yours)


## Cards slide from one seat to the seat on its left: the player's own and those coming to
## the player face up, any passing between the villagers face down, fan to fan. A move of
## the player's puts its note up and holds the queue while it stands; a move between
## villagers that comes next flies with it.
func _pass_cards(event: RunEvent, yours: bool) -> void:
	var tween: Tween = _start_beat()
	# The hand as it stood before this move, so the cards leave from their places.
	_cards.show_hand(event)
	var flight: float = _fly(tween, event)
	var landing: Array[RunEvent] = [event]
	if yours:
		var next: RunEvent = _player.next_event()
		if next != null and next.type == RunEvent.Type.CARDS_PASSED and not touches_you(next):
			_ahead = next
			landing.append(next)
			flight = maxf(flight, _fly(tween, next, event.listed().size()))
		_say(event)
	tween.chain().tween_callback(_cards.show_hand)
	tween.tween_callback(_land.bind(landing))
	tween.tween_callback(_put_away)
	_player.hold(note.remaining() if yours else flight)


func _land(events: Array[RunEvent]) -> void:
	for event: RunEvent in events:
		landed.emit(event)


## True when a move of cards is from the player's seat or to it.
static func touches_you(event: RunEvent) -> bool:
	return event.seat == Seats.PLAYER or event.value == Seats.PLAYER


## Sends event's cards on their way in tween, its backs from the first-th on, and returns
## the seconds they take to land.
func _fly(tween: Tween, event: RunEvent, first: int = 0) -> float:
	var card_ids: Array[int] = event.listed()
	var from: int = event.seat
	var to: int = event.value
	var faces: bool = touches_you(event)
	if from == Seats.PLAYER:
		_hand_view.hide_cards(card_ids)
	for index: int in card_ids.size():
		var flier: Control = _flier(card_ids[index], faces, first + index)
		var start: Vector2 = _seat_point(from, card_ids[index]) - flier.size / 2.0
		var end: Vector2 = _seat_point(to) - flier.size / 2.0
		flier.position = start - global_position
		flier.scale = Vector2.ONE * (1.0 if from == Seats.PLAYER or not faces else BOT_SCALE)
		flier.visible = true
		var delay: float = index * FLY_STAGGER
		var fly: PropertyTweener = tween.parallel().tween_property(
			flier, "position", end - global_position, FLY_TIME
		)
		fly.set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		var landing: float = 1.0 if to == Seats.PLAYER or not faces else BOT_SCALE
		tween.parallel().tween_property(flier, "scale", Vector2.ONE * landing, FLY_TIME).set_delay(
			delay
		)
	return FLY_TIME + maxi(card_ids.size() - 1, 0) * FLY_STAGGER


## Where a seat's cards leave from or land: a card in the player's hand, or a villager's fan.
func _seat_point(seat: int, card_id: int = -1) -> Vector2:
	return _cards.point(seat, card_id) if seat == Seats.PLAYER else _cards.fan_point(seat)


## The note for a move of the player's: which debuff moved which cards, to or from whom.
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
	var shown: String = ", ".join(names)
	var other: String = _table.names().get(event.value if from_you else event.seat, "")
	note.say(tr(key).format({"card": shown, "cards": shown, "name": other}))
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


## The seized plot card is held up on a cut-in's band, where a face would be, and torn.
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
	var shout: float = callout.shout(
		tr("callout.plot_seized"),
		Callout.Tier.CUT_IN,
		ScreenKit.LOSS,
		sub,
		null,
		true,
		torn.held_size()
	)
	beats_played += 1
	_player.hold(torn.tear(card, callout.held_place(), callout.held_scale(), shout))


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
