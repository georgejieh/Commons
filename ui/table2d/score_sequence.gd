class_name ScoreSequence
extends Node
## Acts out a scored play on the tally: each card ticks Grain up, the Rate and Zeal are
## stamped, then each Cadre, card mark, level or debuff that changed the score fires in the
## order applied, and the total rolls up and lands. Table pace scales the timing, a click or
## Enter hurries it, and reduced motion drops the movement but keeps figures, tags and
## sounds. The table's events wait for it (EventPlayer.waits_on).

## Emitted when the sequence is hurried; timed effects should run `speed` times faster.
signal hurried(speed: float)
## Emitted when a beat starts, with its kind and the step index it shows (-1 for none).
signal beat_began(kind: ScoreBeats.Kind, step_index: int)
## Emitted when the play has been acted out to its stamped total.
signal finished

## Pitch of the Zeal stamp above the first chime, in semitones.
const ZEAL_LIFT: float = 5.0
## Clearance in pixels between the tally's motion and the cards, hand and column.
const GAP: float = 6.0
## Fraction of the roll beat spent rolling the total up.
const ROLL_SHARE: float = 0.85

## The tally that shows the figures; set by TableMoments.
var tally: ScoreTally
## Source of the flying tags; set by TableMoments.
var fx: TableFx
## Trick pile whose cards tick and flash; set by TableMoments.
var pile: TrickPile
## Cadre board whose cards jiggle when they change the score; set by attach().
var board: NoticeBoard = null
## Rules slip that pulses when a rule changes the score; set by attach().
var strip: DebuffStrip = null
## Run whose Cadre counts the board shows; set by attach().
var controller: RunController = null
## The Quota's target, which sets how heavily a total lands.
var target: float = 0.0
## True while villagers' plays run at the hurried pace, such as while the player sits out.
var hurrying_villagers: bool = false

var _tween: Tween = null
var _roll: Tween = null
var _event: RunEvent = null
var _steps: Array[ScoreStep] = []
var _beats: ScoreBeats = null
var _speed: float = 1.0
var _ticks: int = 0
var _chimes: int = 0
var _cuts: int = 0
var _beads: int = 0
var _bead_count: int = 0
## True while place() runs, because resizing the tally calls it again.
var _placing: bool = false


## Sets the Cadre board, rules slip and run that steps can point at besides the pile.
func attach(notice_board: NoticeBoard, rules: DebuffStrip, run: RunController) -> void:
	board = notice_board
	strip = rules
	controller = run


## Acts out a PLAY_SCORED event at `pace`, where 1 is the player's own play at Standard.
## Returns the duration in seconds, or 0 if there is nothing to act out.
func play(event: RunEvent, pace: float) -> float:
	stop()
	_event = event
	_steps = event.steps if not event.steps.is_empty() else ScoreSequence.plain_steps(event)
	tally.begin(event.zeal)
	_reserve()
	place()
	if pace <= 0.0:
		_show_at_once()
		return 0.0
	_ticks = 0
	_chimes = 0
	_cuts = 0
	_beads = 0
	_beats = ScoreBeats.lay_out(_steps, pace)
	_tween = create_tween()
	for index: int in _beats.kinds.size():
		_tween.tween_callback(_beat.bind(index))
		_tween.tween_interval(_beats.seconds[index])
	_tween.tween_callback(_done)
	_speed = 1.0
	if hurrying_villagers and event.seat != Seats.PLAYER:
		hurry()
	return _beats.total() / _speed


## Returns true while a play is being acted out.
func is_running() -> bool:
	return _tween != null and _tween.is_valid() and _tween.is_running()


## Speeds up the rest of the sequence to score_hurried of its remaining time.
func hurry() -> void:
	if not is_running() or _speed > 1.0:
		return
	_speed = 1.0 / maxf(UiMotion.PRESETS.score_hurried, 0.01)
	for running: Tween in [_tween, _roll]:
		if running != null and running.is_valid():
			running.set_speed_scale(_speed)
	hurried.emit(_speed)


## Returns the steps of the current or last sequence. Used by tests.
func steps() -> Array[ScoreStep]:
	return _steps


## Stops the sequence immediately.
func stop() -> void:
	for running: Tween in [_tween, _roll]:
		UiMotion.end(running)
	_tween = null
	_roll = null


## A click or Enter hurries a running sequence.
func _unhandled_input(event: InputEvent) -> void:
	if not is_running():
		return
	var mouse_event: InputEventMouseButton = event as InputEventMouseButton
	var clicked: bool = (
		mouse_event != null
		and mouse_event.pressed
		and mouse_event.button_index == MOUSE_BUTTON_LEFT
	)
	if clicked or event.is_action_pressed("ui_accept"):
		hurry()
		get_viewport().set_input_as_handled()


## Returns the screen area the tally stays inside: below the lowest laid card, above the
## lifted hand cards, and centred on the board's centre line, as wide as the nearer of the
## pile's left edge and the action column allows.
func room() -> Rect2:
	var top: float = pile.global_position.y + pile.reach_below() + GAP
	var lift_height: float = HandView.LIFT + HandView.ARMED_LIFT
	var bottom: float = TableDesk.DESK.hand.position.y - lift_height - GAP
	var centre: float = TableDesk.centre_x()
	var half_width: float = minf(
		centre - pile.global_position.x, TableDesk.DESK.actions.position.x - GAP - centre
	)
	return Rect2(centre - half_width, top, half_width * 2.0, bottom - top)


## Centres the tally in room(), scaling it down only if its motion would not fit.
func place() -> void:
	if pile == null or _placing:
		return
	_placing = true
	var box: Rect2 = room()
	tally.scale = Vector2.ONE
	# Reset the size so a width left by a long figure is released.
	tally.reset_size()
	var natural: Vector2 = tally.get_combined_minimum_size()
	var reach: Vector2 = tally.reach()
	var fit_scale: float = minf(
		1.0,
		minf(
			(box.size.x - 2.0 * reach.x) / maxf(natural.x, 1.0),
			(box.size.y - 2.0 * reach.y) / maxf(natural.y, 1.0)
		)
	)
	tally.scale = Vector2.ONE * fit_scale
	var origin: Vector2 = tally.get_parent_control().global_position
	tally.position = box.get_center() - natural * fit_scale / 2.0 - origin
	_placing = false


## Reserves each chit's width for every figure it will show, so nothing shifts as they change.
func _reserve() -> void:
	var texts: Array[Array] = [[Strings.score(0.0)], [], [], [Strings.score(_event.amount)]]
	for step: ScoreStep in _steps:
		if step.figure < ScoreStep.Figure.TOTAL:
			texts[step.figure].append(_figure_text(step.figure, step.after))
	for index: int in texts.size():
		var chit_texts: Array[String] = []
		chit_texts.assign(texts[index])
		tally.reserve(index, chit_texts)


## Returns steps for a play with none recorded: Grain, Rate, Zeal and any remaining
## multiplier. Plays scored by the run always record steps; only synthetic plays lack them.
static func plain_steps(event: RunEvent) -> Array[ScoreStep]:
	var trail: Array[ScoreStep] = []
	trail.append(
		_made(ScoreStep.Figure.GRAIN, ScoreStep.Source.CARD, ScoreStep.Op.ADD, event.grain, 0.0)
	)
	trail.append(
		_made(ScoreStep.Figure.RATE, ScoreStep.Source.HAND, ScoreStep.Op.SET, event.rate, 0.0)
	)
	trail.append(_made(ScoreStep.Figure.ZEAL, ScoreStep.Source.START, ScoreStep.Op.SET, 1.0, 0.0))
	if not is_equal_approx(event.zeal, 1.0):
		trail.append(
			_made(
				ScoreStep.Figure.ZEAL,
				ScoreStep.Source.MODIFIER,
				ScoreStep.Op.ADD,
				event.zeal - 1.0,
				1.0
			)
		)
	var product: float = event.grain * event.rate * event.zeal
	if product > 0.0 and not is_equal_approx(product, event.amount):
		var share: float = event.amount / product
		trail.append(
			_made(
				ScoreStep.Figure.TOTAL, ScoreStep.Source.MODIFIER, ScoreStep.Op.MUL, share, product
			)
		)
	return trail


static func _made(
	figure: ScoreStep.Figure,
	source: ScoreStep.Source,
	op: ScoreStep.Op,
	value: float,
	before: float
) -> ScoreStep:
	return ScoreStep.new(figure, source, op, value, before, ScoreStep.applied(op, before, value))


## Returns a short description of a step, such as "+30 Grain" or "×1.5 Zeal", wrapped in
## its modifier's label when it has one, such as "Kitty: +10 Grain".
static func tag_text(step: ScoreStep) -> String:
	var plain: String = _plain_tag(step)
	if step.label_key.is_empty():
		return plain
	return TranslationServer.translate(step.label_key).format({"tag": plain})


static func _plain_tag(step: ScoreStep) -> String:
	var name_key: String = "tally.total"
	if step.figure == ScoreStep.Figure.COUPONS:
		name_key = "score.step.coupons" if step.value != 1.0 else "score.step.coupon"
	elif step.figure != ScoreStep.Figure.TOTAL:
		name_key = "keyword.%s.name" % ScoreTally.WORDS[step.figure]
	var title: String = TranslationServer.translate(name_key)
	var key: String = "score.step.set"
	var value: String = _figure_text(step.figure, step.after)
	if step.op == ScoreStep.Op.ADD:
		key = "score.step.add" if step.value >= 0.0 else "score.step.less"
		value = _figure_text(step.figure, absf(step.value))
	elif step.op == ScoreStep.Op.MUL and step.figure != ScoreStep.Figure.RATE:
		key = "score.step.times"
		value = Strings.factor(step.value)
	return TranslationServer.translate(key).format({"value": value, "figure": title})


static func _figure_text(figure: ScoreStep.Figure, value: float) -> String:
	if figure != ScoreStep.Figure.RATE and figure != ScoreStep.Figure.ZEAL:
		return Strings.score(value)
	return Strings.factor(value)


func _beat(index: int) -> void:
	var seconds: float = _beats.seconds[index]
	var step_at: int = _beats.step_index[index]
	beat_began.emit(_beats.kinds[index], step_at)
	match _beats.kinds[index]:
		ScoreBeats.Kind.ENTER:
			tally.figure(ScoreTally.GRAIN, Strings.score(0.0), false)
		ScoreBeats.Kind.TICK:
			var step: ScoreStep = _steps[step_at]
			tally.figure(ScoreTally.GRAIN, Strings.score(step.after), true)
			pile.tick_card(step.card_id, seconds)
			Audio.play(AudioEvents.SCORE_TICK, ScoreBeats.semitones(_ticks))
			_ticks += 1
		ScoreBeats.Kind.RATE:
			tally.figure(ScoreTally.RATE, Strings.factor(_steps[step_at].after), true)
			Audio.play(AudioEvents.SCORE_RATE)
		ScoreBeats.Kind.ZEAL:
			tally.figure(ScoreTally.ZEAL, Strings.factor(_steps[step_at].after), true)
			Audio.play(AudioEvents.SCORE_ZEAL, ZEAL_LIFT)
		ScoreBeats.Kind.STEP:
			_fire(_steps[step_at], seconds)
		ScoreBeats.Kind.ROLL:
			_start_roll(seconds)
		ScoreBeats.Kind.STAMP:
			_stamp()


## Fires one score-changing step: moves its source, plays its sound, bumps its figure and
## shows its tag.
func _fire(step: ScoreStep, seconds: float) -> void:
	var source_rect: Rect2 = _point_at(step, seconds)
	if step.figure == ScoreStep.Figure.TOTAL:
		var product: float = step.before
		tally.show_scale(ScoreTally.scale_percent(1.0, 1.0, product, step.after))
	elif step.figure != ScoreStep.Figure.COUPONS:
		tally.figure(step.figure, _figure_text(step.figure, step.after), true)
	if not source_rect.has_area():
		# A coupon has no chit of its own, so its tag is placed over the total's chit.
		var chit_center: Vector2 = tally.tile_center(mini(step.figure, ScoreStep.Figure.TOTAL))
		source_rect = Rect2(
			chit_center - Vector2(1.0, tally.size.y * tally.scale.y / 2.0), Vector2(2.0, 2.0)
		)
	fx.tag(ScoreSequence.tag_text(step), source_rect, ScoreSequence.ink_of(step))
	if step.is_cut():
		Audio.play(AudioEvents.SCORE_CUT, -ScoreBeats.semitones(_cuts))
		_cuts += 1
	else:
		Audio.play(AudioEvents.SCORE_CHIME, ScoreBeats.semitones(_chimes))
		_chimes += 1


## Returns the colour of a step's tag: its figure's colour, or the loss colour for a cut.
static func ink_of(step: ScoreStep) -> Color:
	if step.is_cut():
		return ScreenKit.LOSS
	if step.figure == ScoreStep.Figure.TOTAL:
		return ScreenKit.SEAL
	if step.figure == ScoreStep.Figure.COUPONS:
		return ScreenKit.COUPON
	return Color(Keywords.INKS[ScoreTally.WORDS[step.figure]])


## Animates the source of a step (a Cadre card on the board, a card on the pile, or the rules
## slip for a debuff or boss) and returns its screen rect. Returns an empty rect when the
## source is not visible, such as a level.
func _point_at(step: ScoreStep, seconds: float) -> Rect2:
	var source_rect: Rect2 = Rect2()
	if step.modifier_kind == ModifierDef.Kind.CADRE and board != null and controller != null:
		source_rect = board.jiggle(controller, step.source_id, seconds)
	if step.card_id >= 0:
		var card: Rect2 = pile.flash_card(step.card_id, seconds)
		if not source_rect.has_area():
			source_rect = card
	var is_rule: bool = step.modifier_kind in [ModifierDef.Kind.DEBUFF, ModifierDef.Kind.BOSS_TWIST]
	if not source_rect.has_area() and is_rule and strip != null and strip.is_visible_in_tree():
		UiMotion.pulse(strip)
		source_rect = strip.get_global_rect()
	return source_rect


func _start_roll(seconds: float) -> void:
	var total: float = _event.amount
	tally.figure(ScoreTally.TOTAL, Strings.score(0.0), false)
	_beads = 0
	var bead_seconds: float = 0.05
	_bead_count = clampi(
		roundi(seconds / bead_seconds),
		UiMotion.PRESETS.score_least_beads,
		UiMotion.PRESETS.score_beads
	)
	_roll = create_tween()
	_roll.set_speed_scale(_speed)
	_roll.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	# Finish before the stamp so the last bead never lands on it.
	_roll.tween_method(_rolling.bind(total), 0.0, 1.0, seconds * ROLL_SHARE)


func _rolling(share: float, total: float) -> void:
	tally.figure(ScoreTally.TOTAL, Strings.score(total * share), false)
	while _beads < _bead_count and share >= float(_beads + 1) / _bead_count:
		Audio.play(AudioEvents.SCORE_ROLL, ScoreBeats.semitones(_beads))
		_beads += 1


## Lands the total with a stamp, heavier and with a tally shake for a play worth much of
## the Quota, then lets the table send it to the ledger.
func _stamp() -> void:
	UiMotion.end(_roll)
	_roll = null
	var total_text: String = Strings.score(_event.amount)
	tally.figure(ScoreTally.TOTAL, total_text, true, true)
	var share: float = _event.amount / target if target > 0.0 else 0.0
	var weight: float = clampf(share / maxf(UiMotion.PRESETS.score_heavy, 0.0001), 0.0, 1.0)
	var heavy: bool = weight >= 1.0
	Audio.play(AudioEvents.SCORE_LAND_HEAVY if heavy else AudioEvents.SCORE_LAND)
	tally.shake(UiMotion.PRESETS.score_shake * weight, UiMotion.PRESETS.score_stamp)
	tally.land(total_text)


func _done() -> void:
	_tween = null
	tally.fade_after(ScoreTally.LINGER)
	finished.emit()


func _show_at_once() -> void:
	for step: ScoreStep in _steps:
		if step.figure < ScoreStep.Figure.TOTAL:
			tally.figure(step.figure, _figure_text(step.figure, step.after), false)
		elif step.figure == ScoreStep.Figure.TOTAL:
			tally.show_scale(ScoreTally.scale_percent(1.0, 1.0, step.before, step.after))
	var total_text: String = Strings.score(_event.amount)
	tally.figure(ScoreTally.TOTAL, total_text, false)
	tally.land(total_text)
	tally.fade_after(ScoreTally.LINGER)
