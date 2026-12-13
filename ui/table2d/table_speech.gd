class_name TableSpeech
extends RefCounted
## Turns run events into what villagers say at the table, using lines from the SpeechBook.
## Each seat cycles through a salt so the same events give the same lines without global
## random. One villager talks at a time; waiting lines queue, and chatter is dropped before
## announcements. No two villagers say the same line in a round.

## Emitted when a villager says a line; tests count lines here, since the table voices them.
signal spoke(seat: int, event: String, line: SpeechLine)

## The lines every villager can say for each event, and the slogans.
const BOOK: SpeechBook = preload("res://data/ui/speech_book.tres")
## The work team's visit lines, the event they replace, their chance and their stream name.
const VISIT: WorkTeamTalk = preload("res://data/ui/work_team_talk.tres")
## The conditions that select lines, their order and the share of lines they take.
const RULES: SpeechRules = preload("res://data/ui/speech_rules.tres")
## Offsets each seat's salt so two villagers rarely pick the same line together.
const SEAT_SALT: int = 7
## The most lines that can wait at once.
const QUEUE_MAX: int = 3
## Events that start a deal, which let a seat say its condition lines again.
const DEALS: Array[RunEvent.Type] = [
	RunEvent.Type.SET_STARTED, RunEvent.Type.DEALT, RunEvent.Type.REDEALT
]
## Events that are only chatter; the first is dropped when the queue overflows.
const CHATTER: Array[String] = ["pass", "call", "no_call"]
## Step (the golden ratio's fraction) that spreads a seat's line count evenly over 0 to 1,
## so the share of slogans is the same over any run of lines.
const SPREAD: float = 0.618034
## Offset of the condition share along the same spread, so slogans and condition lines
## rarely fall on the same line.
const SHARE_PHASE: float = 0.5

## True while the table skips ahead: lines show at once, without voice.
var hurrying: bool = false
## The board's dread, whose slogan weight turns lines into slogans; null means no slogans.
var dread: DreadLayers = null

var _seats: Dictionary[int, SeatPanel] = {}
var _said: Dictionary[int, int] = {}
var _landlord: int = Seats.NONE
## The seat that currently holds the landlord bid, to tell a grab from a call.
var _holder: int = Seats.NONE
## Each seat's family lines, used alongside the shared book.
var _books: Dictionary[int, SpeechBook] = {}
## Each seat's voice and letter bank. A seat without one speaks silently.
var _voices: Dictionary[int, VoiceProfile] = {}
var _voice_banks: Dictionary[int, String] = {}
## Which conditions hold for each villager.
var _conditions: SpeechConditions = SpeechConditions.new()
## Text keys of the lines said this round.
var _used: Dictionary[String, bool] = {}
## Text key of the line each seat said last, so another seat avoids it.
var _last: Dictionary[int, String] = {}
## Lines waiting for the table to go quiet, oldest first.
var _waiting: Array[WaitingLine] = []
## Random stream for work team visit lines; null when the run has no file entries.
var _visit: RandomStream = null


## Sets the seat panels to speak at and, when `app` is given, the villagers' own books,
## voices and state; `queue` is the event player, when there is one.
func setup(seats: Dictionary[int, SeatPanel], app: App = null, queue: EventPlayer = null) -> void:
	_seats = seats
	_waiting.clear()
	_used.clear()
	_last.clear()
	var has_run: bool = app != null and app.controller.has_run()
	_conditions.setup(app.controller.seats if has_run else null, queue)
	for seat: int in seats:
		if not seats[seat].speech_finished.is_connected(_on_finished):
			seats[seat].speech_finished.connect(_on_finished)
	_books.clear()
	_voices.clear()
	_voice_banks.clear()
	_visit = null
	if app == null:
		return
	_visit = visit_stream(app.controller)
	for seat: int in seats:
		var book: SpeechBook = app.seat_speech(seat)
		if book != null:
			_books[seat] = book
		var voice: VoiceProfile = app.seat_voice(seat)
		if voice != null:
			_voices[seat] = voice
			_voice_banks[seat] = app.seat_voice_bank(seat)
		seats[seat].speech_skipped.connect(Audio.voice.stop)


## Speaks for `event`, if anyone would. A villager's last line is cleared when they act
## again. While `replaying`, it only records which conditions hold.
func on_event(event: RunEvent, replaying: bool = false) -> void:
	_conditions.note(event, not replaying)
	if replaying:
		return
	if DEALS.has(event.type):
		_used.clear()
	if event.type == RunEvent.Type.BID:
		_hush(event.seat)
		say(event.seat, _bid_word(event))
		return
	if event.type != RunEvent.Type.ROUND:
		return
	var played: RoundEvent = event.round_event
	if played.type == RoundEvent.Type.PLAYED or played.type == RoundEvent.Type.PASSED:
		_hush(played.seat)
	match played.type:
		RoundEvent.Type.ROUND_STARTED:
			_landlord = played.seat
			_holder = Seats.NONE
		RoundEvent.Type.PASSED:
			say(played.seat, "pass")
		RoundEvent.Type.ANNOUNCED:
			say(played.seat, "cards_left", {"count": played.value})
		RoundEvent.Type.PLAYED:
			var type: Pattern.Type = played.pattern.type
			if type == Pattern.Type.BOMB or type == Pattern.Type.ROCKET:
				say(played.seat, "bomb")
		RoundEvent.Type.ROUND_ENDED:
			for seat: int in _seats:
				var same_side: bool = (seat == _landlord) == (played.seat == _landlord)
				say(seat, "won" if same_side else "lost")


func _bid_word(event: RunEvent) -> String:
	if event.value != 1:
		return "no_call"
	var word: String = "call" if _holder == Seats.NONE else "grab"
	_holder = event.seat
	return word


## Returns how many lines the table has said, for tests.
func lines_said() -> int:
	var total: int = 0
	for seat: int in _said:
		total += _said[seat]
	return total


## Says one line for `event` at `seat`, if the seat has a panel and a line exists.
func say(seat: int, event: String, fields: Dictionary = {}) -> void:
	if not _seats.has(seat):
		return
	if not hurrying and _talking_besides(seat):
		_wait(WaitingLine.new(seat, event, fields))
		return
	var said_count: int = _said.get(seat, 0)
	_said[seat] = said_count + 1
	var salt: int = said_count + seat * SEAT_SALT
	var line: SpeechLine = _pick(seat, event, salt)
	if line == null:
		return
	var slogan: SpeechLine = _slogan(event, salt)
	if slogan != null:
		line = slogan
	var visit_line: SpeechLine = _visit_line(event)
	if visit_line != null:
		line = visit_line
	_speak(seat, event, line, fields)
	if line == slogan and _slogan_weight() >= dread.config.effect_tuning.unison_at:
		for other: int in _seats:
			if other != seat:
				_speak(other, event, line, fields)


## Picks a line for `event` at `seat`: a line for the first condition in the rules' order
## that holds, has an unsaid line and is a one-time event or falls in the share; otherwise
## an ordinary line. Null when there is none.
func _pick(seat: int, event: String, salt: int) -> SpeechLine:
	var in_share: bool = fposmod(salt * SPREAD + SHARE_PHASE, 1.0) < RULES.share
	for condition: String in RULES.order:
		var happens_once: bool = RULES.is_once(condition)
		if not (happens_once or in_share) or not _conditions.holds(seat, condition):
			continue
		var unsaid: Array[SpeechLine] = _unsaid(seat, event, condition)
		if unsaid.is_empty():
			continue
		var line: SpeechLine = unsaid[posmod(salt, unsaid.size())]
		_used[line.text_key] = true
		if happens_once:
			_conditions.spend(seat, condition)
		return line
	return _ordinary(seat, event, salt)


## Picks an ordinary line for `event` at `seat`, family lines first: one not yet said this
## round, else any but the line another seat said last, else any. Null when there is none.
func _ordinary(seat: int, event: String, salt: int) -> SpeechLine:
	var choices: Array[SpeechLine] = BOOK.lines_for(event)
	if _books.has(seat):
		choices = _books[seat].lines_for(event) + choices
	if choices.is_empty():
		return null
	var fresh: Array[SpeechLine] = choices.filter(
		func(line: SpeechLine) -> bool: return not _used.has(line.text_key)
	)
	if fresh.is_empty():
		fresh = choices.filter(func(line: SpeechLine) -> bool: return not _beside(seat, line))
	if fresh.is_empty():
		fresh = choices
	var picked: SpeechLine = fresh[posmod(salt, fresh.size())]
	_used[picked.text_key] = true
	return picked


## True when another seat than `seat` said `line` last.
func _beside(seat: int, line: SpeechLine) -> bool:
	for other: int in _last:
		if other != seat and _last[other] == line.text_key:
			return true
	return false


## Lines for `event` under `condition`, family lines first, not yet said this round.
func _unsaid(seat: int, event: String, condition: String) -> Array[SpeechLine]:
	var lines: Array[SpeechLine] = BOOK.conditioned(event, condition)
	if _books.has(seat):
		lines = _books[seat].conditioned(event, condition) + lines
	return lines.filter(func(line: SpeechLine) -> bool: return not _used.has(line.text_key))


## Shows and voices `line` at `seat`.
func _speak(seat: int, event: String, line: SpeechLine, fields: Dictionary) -> void:
	var text: String = tr(line.text_key).format(fields)
	var reveal: PackedFloat32Array = PackedFloat32Array()
	if _voices.has(seat):
		var voice: VoiceProfile = _voices[seat]
		reveal = Audio.voice.speak(seat, text, line.mood, voice, _voice_banks[seat]).reveal
	_seats[seat].say(text, reveal)
	_last[seat] = line.text_key
	spoke.emit(seat, event, line)
	if hurrying:
		_seats[seat].skip_speech()


## A slogan to replace the picked line for `event`, at the share the slogan weight gives,
## or null.
func _slogan(event: String, salt: int) -> SpeechLine:
	var weight: float = _slogan_weight()
	if (
		weight <= 0.0
		or fposmod(salt * SPREAD, 1.0) >= dread.config.effect_tuning.slogan_share(weight)
	):
		return null
	var slogans: Array[SpeechLine] = BOOK.slogans_for(event)
	return null if slogans.is_empty() else slogans[posmod(salt, slogans.size())]


func _slogan_weight() -> float:
	return 0.0 if dread == null else dread.effect_weight(DreadEffects.SLOGANS)


## The stream for work team visit lines, seeded from the run, Year and Quota; null when
## the run has no file entries.
static func visit_stream(controller: RunController) -> RandomStream:
	if controller == null or not controller.has_run():
		return null
	var state: RunView = controller.run
	if state.file_entries() <= 0:
		return null
	var stream_name: String = VISIT.stream % [state.year(), state.set_index()]
	return RandomStream.new(RandomStreams.derive_seed(state.run_seed(), stream_name))


## A work team line to replace `event`'s line, at the configured chance, or null.
func _visit_line(event: String) -> SpeechLine:
	if _visit == null or event != VISIT.event or VISIT.lines.is_empty():
		return null
	if _visit.next_float() >= VISIT.chance:
		return null
	return VISIT.lines[_visit.next_int(0, VISIT.lines.size() - 1)]


## Shows every line still typing, then every waiting line, and stops every voice.
func skip_all() -> void:
	hurrying = true
	for seat: int in _seats:
		_seats[seat].skip_speech()
	while not _waiting.is_empty():
		var line: WaitingLine = _waiting.pop_front()
		say(line.seat, line.event, line.fields)
	hurrying = false
	Audio.voice.stop_all()


## Clears `seat`'s speech, stops its voice and drops its waiting lines; if the table is then
## quiet, the next waiting line starts.
func _hush(seat: int) -> void:
	if not _seats.has(seat):
		return
	_waiting = _waiting.filter(func(line: WaitingLine) -> bool: return line.seat != seat)
	if _voices.has(seat):
		Audio.voice.stop(seat)
	_seats[seat].say("")
	if not _waiting.is_empty() and not _talking_besides(Seats.NONE):
		_on_finished(seat)


## Returns how many lines are waiting, for tests.
func waiting_count() -> int:
	return _waiting.size()


func _wait(line: WaitingLine) -> void:
	for index: int in _waiting.size():
		if _waiting[index].seat == line.seat and _waiting[index].event == line.event:
			_waiting.remove_at(index)
			break
	_waiting.append(line)
	if _waiting.size() <= QUEUE_MAX:
		return
	var drop_index: int = 0
	for index: int in _waiting.size():
		if CHATTER.has(_waiting[index].event):
			drop_index = index
			break
	_waiting.remove_at(drop_index)


## True while a seat other than `seat` is typing a line.
func _talking_besides(seat: int) -> bool:
	for other: int in _seats:
		if other != seat and _seats[other].is_typing():
			return true
	return false


func _on_finished(_seat: int) -> void:
	if _waiting.is_empty():
		return
	var line: WaitingLine = _waiting.pop_front()
	say(line.seat, line.event, line.fields)


## A line a villager says once the table is quiet.
class WaitingLine:
	extends RefCounted
	## The seat that will say the line.
	var seat: int
	## The event the line answers.
	var event: String
	## The fields filled into the line's text.
	var fields: Dictionary

	func _init(at_seat: int, for_event: String, with_fields: Dictionary) -> void:
		seat = at_seat
		event = for_event
		fields = with_fields
