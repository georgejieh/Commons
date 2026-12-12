class_name TableSpeech
extends RefCounted
## Turns run events into what villagers say at the table. Lines come from the SpeechBook by
## event. Each seat cycles through a salt, so the same events in the same order always give
## the same lines, with no global random. One villager talks at a time: a line for another
## seat waits in a short queue until the one typing out ends. A seat's newer line for the
## same event replaces its older one, and when the queue overflows, idle chatter goes
## before announcements. Skipping shows every waiting line at once, silently. In a run that
## began with an entry in the family's file (ADR 0022), a villager's line for one moment is
## now and then about the work team's visit instead, drawn on the table's own seeded
## stream; a run with no entry draws nothing. On a corrupted profile under Denunciation,
## ordinary lines turn by degrees into the speech book's slogans, the share from the
## dread's slogan weight on a fixed sequence; at the last stages the other villager says
## the same slogan at once. A villager for whom a condition holds (SpeechConditions) says a
## line for it in place of an ordinary one: a happening once, at its next line that has
## one; a lasting condition at the rules' share of its lines, on its own fixed sequence;
## the first in the rules' order with a line nobody at the table has said this round, so
## two villagers never say the same one, and an ordinary line when none is left. An
## ordinary line is one nobody has said this round either, while the event has one left;
## after that, at the least not the line the other villager said last.

## A villager said a line, for tests: the table voices the line itself, and tests count
## what was said here.
signal spoke(seat: int, event: String, line: SpeechLine)

## The shared speech book: the lines every villager can say for each event, and the slogans.
const BOOK: SpeechBook = preload("res://data/ui/speech_book.tres")
## The work team's talk: the lines, the event, the chance and the stream name for its visits.
const VISIT: WorkTeamTalk = preload("res://data/ui/work_team_talk.tres")
## The conditions lines are said under, their order and their share.
const RULES: SpeechRules = preload("res://data/ui/speech_rules.tres")
## Spreads the seats' salts so two villagers rarely say the same line together.
const SEAT_SALT: int = 7
## The most lines that wait at once.
const QUEUE_MAX: int = 3
## The events that start a round's dealing, when a seat's conditioned lines may be said again.
const DEALS: Array[RunEvent.Type] = [
	RunEvent.Type.SET_STARTED, RunEvent.Type.DEALT, RunEvent.Type.REDEALT
]
## The events that are only chatter, the first dropped when more lines wait than fit.
const CHATTER: Array[String] = ["pass", "call", "no_call"]
## Steps each seat's count of lines along an even spread from 0 to 1, so the share of
## slogans comes out the same over any run of lines; the golden ratio's fraction.
const SPREAD: float = 0.618034
## Where a lasting condition's share starts along the same spread, half a turn from the
## slogans', so the two rarely fall on the same line.
const SHARE_PHASE: float = 0.5

## True while the table skips ahead: every line shows at once, with no voice.
var hurrying: bool = false
## The board's dread, whose slogan weight turns lines into slogans; none says none.
var dread: DreadLayers = null

var _seats: Dictionary[int, SeatPanel] = {}
var _said: Dictionary[int, int] = {}
var _landlord: int = Seats.NONE
## Who holds the landlord seat in the bidding under way, so a grab is told from a call.
var _holder: int = Seats.NONE
## Each seated family's own lines, said alongside the shared book's.
var _books: Dictionary[int, SpeechBook] = {}
## Each seat's voice and letter bank. A seat with none speaks silently.
var _voices: Dictionary[int, VoiceProfile] = {}
var _voice_banks: Dictionary[int, String] = {}
## What holds for each villager, for the lines said under a condition.
var _conditions: SpeechConditions = SpeechConditions.new()
## The lines said at the table this round, by string key.
var _used: Dictionary[String, bool] = {}
## The line each seat said last, by string key, so the next seat's is another.
var _last: Dictionary[int, String] = {}
## Lines waiting for the table to fall quiet, oldest first.
var _waiting: Array[WaitingLine] = []
## The draws for the work team's lines, or null in a run with no entry in the file.
var _visit: RandomStream = null


## Gives the table's speech the seats it speaks at and, when the app is given, the villagers'
## own books, voices and state; queue, when given, holds a round's stakes after its end.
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


## Speaks for event, if anyone would. A villager's last line goes when they act again,
## so nothing said about an earlier play stays up beside a later one. While the table
## replays the Set silently, replaying, it only notes what holds.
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


## What a bid is spoken as: a pass, a call on an open seat, or a grab of a held one.
func _bid_word(event: RunEvent) -> String:
	if event.value != 1:
		return "no_call"
	var word: String = "call" if _holder == Seats.NONE else "grab"
	_holder = event.seat
	return word


## How many lines this table has said, for tests.
func lines_said() -> int:
	var total: int = 0
	for seat: int in _said:
		total += _said[seat]
	return total


## Says one line for event at seat, if the seat has a panel and the book has a line.
func say(seat: int, event: String, fields: Dictionary = {}) -> void:
	if not _seats.has(seat):
		return
	if not hurrying and _talking_besides(seat):
		_wait(WaitingLine.new(seat, event, fields))
		return
	var said: int = _said.get(seat, 0)
	_said[seat] = said + 1
	var salt: int = said + seat * SEAT_SALT
	var line: SpeechLine = _pick(seat, event, salt)
	if line == null:
		return
	var slogan: SpeechLine = _slogan(event, salt)
	if slogan != null:
		line = slogan
	var visit: SpeechLine = _visit_line(event)
	if visit != null:
		line = visit
	_speak(seat, event, line, fields)
	if line == slogan and _slogan_weight() >= dread.config.effect_tuning.unison_at:
		for other: int in _seats:
			if other != seat:
				_speak(other, event, line, fields)


## The line salt picks for event at seat: one for the first condition in the rules' order
## that holds, has a line for event nobody has said this round and is a happening or falls
## in the share; otherwise an ordinary line. Null when there is none.
func _pick(seat: int, event: String, salt: int) -> SpeechLine:
	var in_share: bool = fposmod(salt * SPREAD + SHARE_PHASE, 1.0) < RULES.share
	for condition: String in RULES.order:
		var once: bool = RULES.is_once(condition)
		if not (once or in_share) or not _conditions.holds(seat, condition):
			continue
		var unsaid: Array[SpeechLine] = _unsaid(seat, event, condition)
		if unsaid.is_empty():
			continue
		var line: SpeechLine = unsaid[posmod(salt, unsaid.size())]
		_used[line.text_key] = true
		if once:
			_conditions.spend(seat, condition)
		return line
	return _ordinary(seat, event, salt)


## The ordinary line salt picks for event at seat, the family's own first: one nobody at
## the table has said this round while there is one, then any but the line another seat
## said last, then any. Null when the event has none.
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


## True when line is the one a seat other than seat said last.
func _beside(seat: int, line: SpeechLine) -> bool:
	for other: int in _last:
		if other != seat and _last[other] == line.text_key:
			return true
	return false


## The lines seat has for event under condition, the family's own first, that nobody at
## the table has said this round.
func _unsaid(seat: int, event: String, condition: String) -> Array[SpeechLine]:
	var lines: Array[SpeechLine] = BOOK.conditioned(event, condition)
	if _books.has(seat):
		lines = _books[seat].conditioned(event, condition) + lines
	return lines.filter(func(line: SpeechLine) -> bool: return not _used.has(line.text_key))


## Shows and voices line at seat now.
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


## A slogan in place of the line salt picks for event, at the share the slogan weight
## gives, or null.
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


## The stream the work team's lines draw on, seeded from the run, the Year and the Quota,
## or null when the run began with no entry in the family's file.
static func visit_stream(controller: RunController) -> RandomStream:
	if controller == null or not controller.has_run():
		return null
	var state: RunView = controller.run
	if state.file_entries() <= 0:
		return null
	var name: String = VISIT.stream % [state.year(), state.set_index()]
	return RandomStream.new(RandomStreams.derive_seed(state.run_seed(), name))


## One of the work team's lines in place of event's, at the data's chance, or null.
func _visit_line(event: String) -> SpeechLine:
	if _visit == null or event != VISIT.event or VISIT.lines.is_empty():
		return null
	if _visit.next_float() >= VISIT.chance:
		return null
	return VISIT.lines[_visit.next_int(0, VISIT.lines.size() - 1)]


## Shows every line still typing out, then every waiting line, and stops every voice.
func skip_all() -> void:
	hurrying = true
	for seat: int in _seats:
		_seats[seat].skip_speech()
	while not _waiting.is_empty():
		var line: WaitingLine = _waiting.pop_front()
		say(line.seat, line.event, line.fields)
	hurrying = false
	Audio.voice.stop_all()


## Clears what seat last said, stops its voice and drops its waiting lines. If that
## leaves the table quiet, the next waiting line starts.
func _hush(seat: int) -> void:
	if not _seats.has(seat):
		return
	_waiting = _waiting.filter(func(line: WaitingLine) -> bool: return line.seat != seat)
	if _voices.has(seat):
		Audio.voice.stop(seat)
	_seats[seat].say("")
	if not _waiting.is_empty() and not _talking_besides(Seats.NONE):
		_on_finished(seat)


## How many lines wait for the table to fall quiet, for tests.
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
	var dropped: int = 0
	for index: int in _waiting.size():
		if CHATTER.has(_waiting[index].event):
			dropped = index
			break
	_waiting.remove_at(dropped)


## True while a seat other than seat is typing out a line.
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


## A line a villager will say once the table falls quiet.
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
