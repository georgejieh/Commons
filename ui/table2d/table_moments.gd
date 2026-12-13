class_name TableMoments
extends Control
## One layer over the play area that acts out the table's events. Small beats stay local: a
## pass is tagged on its seat, a card lands with weight, a score is acted out on chits under
## the trick (ScoreSequence) and flies to the ledger. Big beats take the whole screen through
## the Callout: a landlord call or grab, a bomb, the end of a round. It holds the event queue
## for as long as each beat needs and shows only what the run already says.

## Y position of the audit slip's centre on the glass; horizontally it is on the board's
## centre line.
const SLIP_Y: float = 520.0
## Position of the dice bowl, beside the slip in open table so the claims stay readable.
const BOWL_AT: Vector2 = Vector2(1312, 575)
## Seconds the ledger waits after the total lands, while the number flies over.
const FLIGHT: float = 0.35
## Minimum seconds the table waits on a total after its sequence ends.
const MIN_READ: float = 0.05
## Position the kitty is swept to when the player takes it, toward the hand.
const HAND_AT: Vector2 = Vector2(628, 940)
## Table shake per card of a landing play.
const THUMP_PER_CARD: float = 0.025
## Maximum table shake from a plain play.
const THUMP_MAX: float = 0.2
## Table shake from a takeover callout.
const TAKEOVER_SHAKE: float = 0.45

## The full-screen shout for a call, a bomb or a round's end.
var callout: Callout = Callout.new()
## Holds the round's result on the banner until the player dismisses it.
var result: ResultBanner = ResultBanner.new()
## The tally showing a play's Grain, Rate, Zeal and total.
var tally: ScoreTally = ScoreTally.new()
## Acts out each scored play on the tally, the pile, the board and the rules slip.
var sequence: ScoreSequence = ScoreSequence.new()
## The audit slip showing claims, verdicts and what each claim paid.
var slip: AuditSlip = AuditSlip.new()
## The dice bowl used for the audit rolls.
var dice: DiceBowl = DiceBowl.new()
## Layer for points and tags flying over the table.
var fx: TableFx = TableFx.new()
## The top bar showing the Quota and meters, if the table has one.
var hud: TableHud = null
## The run, used to look up the kitty's cards, which the round names by ID only.
var controller: RunController = null
## Seat that an Anonymous Letter forces to pass next; its pass is tagged as forced.
var forced_seat: int = Seats.NONE

var _ledger: Ledger
var _pile: TrickPile
var _motion: TableMotion
var _player: EventPlayer
var _seats: Dictionary[int, SeatPanel] = {}
var _names: Dictionary[int, String] = {}
var _faces: Dictionary[int, Texture2D] = {}
var _landlord: int = Seats.NONE
## The seat holding the landlord bid, and each seat's last bid as a string key.
var _holder: int = Seats.NONE
var _bids: Dictionary[int, String] = {}
## The seat whose score the tally is showing.
var _scoring: int = Seats.NONE
var _target: float = 0.0
var _kitty: KittyShow = KittyShow.new()
## Audit rolls collected until every claim has rolled, and the tween running the dice
## moment.
var _rolls: Array[RunEvent] = []
var _dice_beat: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for layer: Control in [slip, tally, dice, fx, callout, result]:
		add_child(layer)
	for layer: Control in [dice, fx, callout]:
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	slip.center = Vector2(TableDesk.centre_x(), SLIP_Y)
	callout.middle_x = TableDesk.centre_x()
	dice.center = BOWL_AT
	add_child(_kitty)
	move_child(_kitty, 0)
	add_child(sequence)
	sequence.tally = tally
	sequence.fx = fx
	tally.resized.connect(sequence.place)
	tally.landed.connect(_on_landed)


## Sets the ledger, trick pile, motion, event queue, seat panels, names and faces to act on.
func setup(
	ledger: Ledger,
	pile: TrickPile,
	motion: TableMotion,
	player: EventPlayer,
	seat_panels: Dictionary[int, SeatPanel],
	seat_names: Dictionary[int, String],
	faces: Dictionary[int, Texture2D]
) -> void:
	_ledger = ledger
	_pile = pile
	_motion = motion
	_player = player
	_seats = seat_panels
	_names = seat_names
	_faces = faces
	slip.setup(seat_names)
	pile.landed.connect(_on_cards_landed)
	sequence.pile = pile
	sequence.hurried.connect(ledger.hurry)
	player.waits_on = sequence.is_running
	result.setup(callout, player)


## Acts out `event`. With `quiet`, only the bookkeeping is done and the animation skipped,
## for replays.
func on_event(event: RunEvent, quiet: bool = false) -> void:
	# A skip plays the rest at once, so end a dice moment in progress.
	if quiet and (dice.is_showing() or not _rolls.is_empty()):
		_end_dice()
	match event.type:
		RunEvent.Type.SET_STARTED, RunEvent.Type.DEALT:
			if event.type == RunEvent.Type.SET_STARTED:
				_target = event.amount
				if hud != null and not quiet:
					hud.start_quota(_target)
			_holder = Seats.NONE
			_landlord = Seats.NONE
			_bids.clear()
			slip.clear()
			_clear_tally()
			callout.dismiss()
			_end_dice()
			_kitty.visible = false
		RunEvent.Type.BID:
			_on_bid(event.seat, event.value == 1, quiet)
		RunEvent.Type.LANDLORD_CHOSEN:
			_bids.clear()
		RunEvent.Type.ROUND:
			_on_round_event(event.round_event, quiet)
		RunEvent.Type.PLAY_SCORED:
			_on_scored(event, quiet)
		RunEvent.Type.NEED_DECLARED:
			if not quiet:
				_clear_tally()
				slip.claim(event.seat, event.value)
		RunEvent.Type.AUDIT_ROLLED:
			if not quiet:
				_on_rolled(event)
		RunEvent.Type.AUDITED:
			slip.set_verdict(event.seat, event.value == 1)
		RunEvent.Type.SHARE_PAID:
			if not quiet:
				slip.pay(event.seat, event.value)
				if event.seat == Seats.PLAYER:
					_gain(float(event.value), slip.center)
		RunEvent.Type.COMMONS_FORFEITED:
			slip.forfeit()
		RunEvent.Type.STAKES_PAID:
			_ledger.add_stakes(event.value == 1, event.amount)
		RunEvent.Type.BANKED:
			if not quiet and event.seat == Seats.PLAYER:
				_gain(event.amount, _ledger.amount_center(Seats.PLAYER))
		RunEvent.Type.METER_CHANGED:
			if hud != null and not quiet:
				hud.nudge_meter(event.text, event.value)
		RunEvent.Type.SET_ENDED:
			if not quiet:
				_on_set_ended(event.value == 1, event.amount)


## Returns the seat panels, for moments played alongside these.
func seats() -> Dictionary[int, SeatPanel]:
	return _seats


## Returns every seat's name, by seat, for moments played alongside these.
func names() -> Dictionary[int, String]:
	return _names


## Returns a seat's last bid as a string key, or "" outside bidding.
func bid_key(seat: int) -> String:
	return _bids.get(seat, "")


func _on_bid(seat: int, claim: bool, quiet: bool) -> void:
	var key: String = "pass"
	if claim:
		key = "call" if _holder == Seats.NONE else "grab"
		_holder = seat
	_bids[seat] = "bid." + key
	if _seats.has(seat):
		_seats[seat].set_bid(tr("bid." + key))
		if not quiet:
			_seats[seat].bump()
	if quiet or not claim:
		return
	var who: String = "you" if seat == Seats.PLAYER else "sub"
	var line: String = tr("callout.%s.%s" % [key, who]).format({"name": _names.get(seat, "")})
	_shout(tr("callout." + key), Callout.Tier.CUT_IN, ScreenKit.RED, line, seat)


func _on_round_event(event: RoundEvent, quiet: bool) -> void:
	match event.type:
		RoundEvent.Type.ROUND_STARTED:
			_landlord = event.seat
		RoundEvent.Type.KITTY_TAKEN:
			if not quiet:
				_show_kitty(event.seat, event.card_ids)
		RoundEvent.Type.PASSED:
			var is_forced: bool = event.seat == forced_seat
			forced_seat = Seats.NONE
			if not quiet and _seats.has(event.seat):
				_seats[event.seat].flash(tr("campaign.forced" if is_forced else "stamp.pass"))
		RoundEvent.Type.PLAYED:
			# Clear the previous score's tally before the next play's cards arrive.
			if not sequence.is_running():
				_clear_tally()
			var pattern_type: Pattern.Type = event.pattern.type
			if quiet or (pattern_type != Pattern.Type.BOMB and pattern_type != Pattern.Type.ROCKET):
				return
			var word: String = (
				"callout.rocket" if pattern_type == Pattern.Type.ROCKET else "callout.bomb"
			)
			var who: String = _names.get(event.seat, "")
			_shout(tr(word), Callout.Tier.TAKEOVER, ScreenKit.RED, who, event.seat)
		RoundEvent.Type.ROUND_ENDED:
			if quiet:
				return
			_clear_tally()
			var landlord_won: bool = event.seat == _landlord
			var player_won: bool = landlord_won == (_landlord == Seats.PLAYER)
			var line: String = result.line(landlord_won, _landlord, _names)
			var cloth: Color = ScreenKit.RED if player_won else ScreenKit.LOSS
			var word: String = tr("callout.won" if player_won else "callout.lost")
			_shout(word, Callout.Tier.TAKEOVER, cloth, line, Seats.NONE, result.hint())
			result.stand()


## Acts out a play's score under the trick, then sends it to the ledger. The queue waits for
## the sequence and then for the total to be read; the ledger's total rolls when the number
## arrives.
func _on_scored(event: RunEvent, quiet: bool) -> void:
	if quiet:
		sequence.stop()
		_ledger.add_play(event.seat, event.grain, event.rate, event.zeal, event.amount)
		return
	_scoring = event.seat
	var pace: float = (
		_pace() * (1.0 if event.seat == Seats.PLAYER else UiMotion.PRESETS.score_villager)
	)
	sequence.target = _target
	var seconds: float = sequence.play(event, pace)
	var flight: float = FLIGHT if seconds > 0.0 else 0.0
	_ledger.add_play(
		event.seat, event.grain, event.rate, event.zeal, event.amount, seconds + flight
	)
	if seconds > 0.0:
		_player.hold(maxf(ScoreTally.read_time(pace), MIN_READ))


func _on_landed(total_text: String) -> void:
	if _scoring == Seats.NONE or _ledger == null:
		return
	var to: Vector2 = _ledger.amount_center(_scoring)
	fx.fly_off("+" + total_text, tally.total_rect(), to, Color(Keywords.INKS["grain"]))


## Flies `amount` from `from` to the Quota bar, which fills as it lands.
func _gain(amount: float, from: Vector2) -> void:
	if hud == null or amount <= 0.0:
		return
	fx.fly("+" + Strings.score(amount), from, hud.progress_center(), Color(Keywords.INKS["grain"]))
	hud.add_progress(amount, TableFx.FLY_TIME)


## Announces on the whole screen that the Quota was met or missed, before the table is left,
## using the same wording as the bar's figures.
func _on_set_ended(met: bool, progress: float) -> void:
	slip.clear()
	var line: String = tr("callout.quota.sub").format(
		{"progress": Strings.score(progress), "target": Strings.score(_target)}
	)
	if hud != null:
		var bar_line: String = hud.end_line(progress, _target)
		line = line if bar_line.is_empty() else bar_line
		met = ShownFigures.reads_met(met)
	var word: String = tr("callout.quota.met" if met else "callout.quota.missed")
	Audio.play(AudioEvents.QUOTA_MET if met else AudioEvents.QUOTA_MISSED)
	_shout(word, Callout.Tier.TAKEOVER, ScreenKit.RED if met else ScreenKit.LOSS, line, Seats.NONE)


## Collects an audit roll. Once every claim on the slip has rolled, the bowl drops in and all
## the dice are thrown at once; when they settle, each audited seat is called out, the rest
## are marked not audited, and the bowl lifts away. The queue waits for all of it.
func _on_rolled(event: RunEvent) -> void:
	_rolls.append(event)
	if _rolls.size() < slip.claim_count():
		return
	var rolled_seats: Array[int] = []
	var faces: Array[int] = []
	var rolled_names: Array[String] = []
	for roll: RunEvent in _rolls:
		rolled_seats.append(roll.seat)
		faces.append(roll.value)
		rolled_names.append(_names.get(roll.seat, ""))
	var audit_faces: int = roundi(_rolls[0].amount)
	_rolls.clear()
	_kill_dice_beat()
	var seconds: float = dice.roll(rolled_seats, faces, audit_faces, rolled_names)
	Audio.play(AudioEvents.DICE_ROLL)
	_dice_beat = create_tween()
	_dice_beat.tween_interval(seconds)
	_dice_beat.tween_callback(_mark_unchecked.bind(rolled_seats, faces, audit_faces))
	var cut_in: float = Callout.seconds_for(Callout.Tier.CUT_IN)
	for seat: int in dice.audited_seats():
		_dice_beat.tween_callback(_call_audit.bind(seat))
		_dice_beat.tween_interval(cut_in)
		seconds += cut_in
	_dice_beat.tween_callback(dice.lift_away)
	_dice_beat.tween_callback(Audio.fill.bind(AudioEvents.MOTION_SETTLE))
	_player.hold(seconds + DiceBowl.lift_seconds())


func _mark_unchecked(rolled_seats: Array[int], faces: Array[int], audit_faces: int) -> void:
	for index: int in rolled_seats.size():
		if faces[index] > audit_faces:
			slip.mark_unchecked(rolled_seats[index])


func _call_audit(seat: int) -> void:
	_shout(tr("callout.audit"), Callout.Tier.CUT_IN, ScreenKit.RED, _names.get(seat, ""), seat)


## Ends the dice moment immediately, stopping anything still running.
func _end_dice() -> void:
	_rolls.clear()
	_kill_dice_beat()
	dice.dismiss()


func _kill_dice_beat() -> void:
	UiMotion.end(_dice_beat)
	_dice_beat = null


## Shows the kitty face up in the middle, then sends it to the landlord.
func _show_kitty(seat: int, card_ids: Array[int]) -> void:
	var cards: Array[CardInstance] = []
	for card_id: int in card_ids:
		if card_id < Deck.SIZE:
			cards.append(controller.table.deck_card(card_id))
	if cards.is_empty() or _player.step <= 0.0:
		return
	var to: Vector2 = HAND_AT
	if _seats.has(seat):
		to = _seats[seat].global_position + _seats[seat].size / 2.0
	# The kitty's wild cards are wild only when they go to the player.
	_player.hold(_kitty.show_cards(_pile, cards, seat == Seats.PLAYER, to))


## Shakes the table by `trauma` for a beat played on it.
func bump(trauma: float) -> void:
	_motion.bump(trauma)


## Shakes the table when a play lands, more for more cards.
func _on_cards_landed(count: int) -> void:
	_motion.bump(minf(THUMP_MAX, THUMP_PER_CARD * count))


## Shows a Callout shout. A shout with a `hint` stays on the banner until dismissed
## (ResultBanner).
func _shout(
	word: String, tier: Callout.Tier, cloth: Color, line: String, seat: int, hint: String = ""
) -> void:
	var face: Texture2D = _faces.get(seat)
	var is_left: bool = seat != Seats.RIGHT
	var seconds: float = callout.shout(word, tier, cloth, line, face, is_left, Vector2.ZERO, hint)
	# The brush-stroke sound plays only if the event has no sound of its own.
	Audio.fill(AudioEvents.CALLOUT_CUT)
	if tier == Callout.Tier.TAKEOVER:
		_motion.bump(TAKEOVER_SHAKE)
	_player.hold(seconds)


## Returns the table's step relative to the default, so a faster table shortens every beat.
func _pace() -> float:
	return _player.step / UiMotion.PRESETS.event_step


## Stops the sequence and hides the tally.
func _clear_tally() -> void:
	sequence.stop()
	tally.clear()
