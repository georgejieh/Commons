class_name SpeechConditions
extends RefCounted
## What holds for each villager at the table, for the lines it says under a condition
## (SpeechRules). This round's happenings and this Set's are read from the events the table
## plays: the player grabbing the seat from a villager, the player's Bomb over its play, the
## rent it paid the player or the share it seized, a caught claim at the audit, and the
## rounds the player has held the seat. A happening is armed only as it plays live, so a
## table built again mid-Set says nothing of what the last one saw, and it holds until it
## is said or its round is dealt again; a caught claim holds until it is said. The
## household's state and memory are read from the run's seats view as they stand: none in
## a run without a roster, as the demo and the arrival are.

## The rules the conditions are named by.
const RULES: SpeechRules = preload("res://data/ui/speech_rules.tres")
## The happenings that end with their round, when the next deal comes.
const ROUND_ONLY: Array[String] = ["rent_paid", "seized", "seat_taken", "bombed"]
## The hunger band each hunger condition names.
const HUNGER: Dictionary[String, VillagerStates.Hunger] = {
	"hungry": VillagerStates.Hunger.HUNGRY, "starving": VillagerStates.Hunger.STARVING
}
## The watch band each watch condition names.
const WATCH: Dictionary[String, VillagerStates.Watch] = {
	"watched": VillagerStates.Watch.WATCHED, "marked": VillagerStates.Watch.MARKED
}
## How the family remembers the player, as the seats view names it, for each memory
## condition: a grudge is bitter.
const DISPOSITION: Dictionary[String, String] = {"grudge": "bitter", "warm": "warm"}

## The run's seats view, for the household's state and memory; null reads none.
var _view: RunSeatsView = null
## The table's event queue, which holds a round's stakes after its end; null reads none.
var _queue: EventPlayer = null
## Each villager seat's happenings armed and not yet said.
var _armed: Dictionary[int, PackedStringArray] = {}
var _landlord: int = Seats.NONE
## Who holds the landlord seat in the bidding under way.
var _holder: int = Seats.NONE
## Who made the last play on the trick under way.
var _last_play: int = Seats.NONE
## How many rounds running the player has started as the landlord.
var _kept: int = 0


## Reads the household's state from view and a round's stakes from queue; either may be
## null.
func setup(view: RunSeatsView, queue: EventPlayer) -> void:
	_view = view
	_queue = queue
	_armed.clear()
	_landlord = Seats.NONE
	_holder = Seats.NONE
	_last_play = Seats.NONE
	_kept = 0


## Notes what event changes. live is false while the table replays the Set silently.
func note(event: RunEvent, live: bool) -> void:
	match event.type:
		RunEvent.Type.SET_STARTED, RunEvent.Type.DEALT, RunEvent.Type.REDEALT:
			for seat: int in _armed:
				for condition: String in ROUND_ONLY:
					_disarm(seat, condition)
			_holder = Seats.NONE
			_last_play = Seats.NONE
		RunEvent.Type.BID:
			if event.value != 1:
				return
			if live and event.seat == Seats.PLAYER and _holder > Seats.PLAYER:
				_arm(_holder, "seat_taken")
			_holder = event.seat
		RunEvent.Type.AUDITED:
			if live and event.value == 1:
				if event.seat == Seats.PLAYER:
					for seat: int in range(1, Seats.COUNT):
						_arm(seat, "you_caught")
				else:
					_arm(event.seat, "caught")
		RunEvent.Type.ROUND:
			_note_round(event.round_event, live)


## True when condition holds for the villager at seat now.
func holds(seat: int, condition: String) -> bool:
	if RULES.is_once(condition):
		return _armed.has(seat) and _armed[seat].has(condition)
	if condition == "seat_kept":
		return _kept >= RULES.kept_rounds
	return _view != null and _of_household(seat, condition)


## True when condition, one of the household's state or memory, holds for seat's.
func _of_household(seat: int, condition: String) -> bool:
	if condition == "back":
		return _view.seat_back(seat)
	if HUNGER.has(condition):
		return _view.seat_hunger(seat) == HUNGER[condition]
	if WATCH.has(condition):
		return _view.seat_watch(seat) == WATCH[condition]
	return DISPOSITION.has(condition) and _view.seat_disposition(seat) == DISPOSITION[condition]


## A happening at seat was said, so it is not said again.
func spend(seat: int, condition: String) -> void:
	_disarm(seat, condition)


func _note_round(event: RoundEvent, live: bool) -> void:
	match event.type:
		RoundEvent.Type.ROUND_STARTED:
			_landlord = event.seat
			_holder = Seats.NONE
			_kept = _kept + 1 if event.seat == Seats.PLAYER else 0
		RoundEvent.Type.PLAYED:
			var type: Pattern.Type = event.pattern.type
			var bomb: bool = type == Pattern.Type.BOMB or type == Pattern.Type.ROCKET
			if live and bomb and event.seat == Seats.PLAYER and _last_play > Seats.PLAYER:
				_arm(_last_play, "bombed")
			_last_play = event.seat
		RoundEvent.Type.TRICK_WON:
			_last_play = Seats.NONE
		RoundEvent.Type.ROUND_ENDED:
			if live and _landlord == Seats.PLAYER and _queue != null:
				var paid: RunEvent = _queue.queued_before_deal(RunEvent.Type.STAKES_PAID)
				if paid != null:
					for seat: int in range(1, Seats.COUNT):
						_arm(seat, "rent_paid" if paid.value == 1 else "seized")


func _arm(seat: int, condition: String) -> void:
	if not _armed.has(seat):
		_armed[seat] = PackedStringArray()
	if not _armed[seat].has(condition):
		_armed[seat].append(condition)


func _disarm(seat: int, condition: String) -> void:
	if _armed.has(seat):
		var at: int = _armed[seat].find(condition)
		if at >= 0:
			_armed[seat].remove_at(at)
