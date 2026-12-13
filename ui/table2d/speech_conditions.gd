class_name SpeechConditions
extends RefCounted
## Tracks which speech conditions (see SpeechRules) hold for each villager. Round and Set
## happenings (the player taking the landlord seat, bombing a villager, rent paid or seized,
## a caught claim at the audit, rounds held as landlord) are read from table events and armed
## only when they play live. Household state and memory are read from the run's seats view;
## runs without a roster, such as the demo and the arrival, have none.

## The speech rules that define the conditions.
const RULES: SpeechRules = preload("res://data/ui/speech_rules.tres")
## Happenings that expire at the next deal.
const ROUND_ONLY: Array[String] = ["rent_paid", "seized", "seat_taken", "bombed"]
## Hunger band for each hunger condition.
const HUNGER: Dictionary[String, VillagerStates.Hunger] = {
	"hungry": VillagerStates.Hunger.HUNGRY, "starving": VillagerStates.Hunger.STARVING
}
## Watch band for each watch condition.
const WATCH: Dictionary[String, VillagerStates.Watch] = {
	"watched": VillagerStates.Watch.WATCHED, "marked": VillagerStates.Watch.MARKED
}
## Disposition name in the seats view for each memory condition.
const DISPOSITION: Dictionary[String, String] = {"grudge": "bitter", "warm": "warm"}

## The run's seats view, for household state and memory; null means none.
var _view: RunSeatsView = null
## The table's event queue, which holds a round's stakes after its end; null means none.
var _queue: EventPlayer = null
## Happenings armed and not yet said, per villager seat.
var _armed: Dictionary[int, PackedStringArray] = {}
var _landlord: int = Seats.NONE
## The seat holding the landlord bid in the current bidding.
var _holder: int = Seats.NONE
## The seat that made the last play in the current trick.
var _last_play: int = Seats.NONE
## Number of consecutive rounds the player has started as the landlord.
var _kept: int = 0


## Sets the seats view for household state and the event queue for a round's stakes; either
## may be null.
func setup(view: RunSeatsView, queue: EventPlayer) -> void:
	_view = view
	_queue = queue
	_armed.clear()
	_landlord = Seats.NONE
	_holder = Seats.NONE
	_last_play = Seats.NONE
	_kept = 0


## Records the effect of `event`. `live` is false while the table silently replays the Set.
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


## Returns true when `condition` holds for the villager at `seat`.
func holds(seat: int, condition: String) -> bool:
	if RULES.is_once(condition):
		return _armed.has(seat) and _armed[seat].has(condition)
	if condition == "seat_kept":
		return _kept >= RULES.kept_rounds
	return _view != null and _of_household(seat, condition)


## Returns true when `condition` (household state or memory) holds for `seat`.
func _of_household(seat: int, condition: String) -> bool:
	if condition == "back":
		return _view.seat_back(seat)
	if HUNGER.has(condition):
		return _view.seat_hunger(seat) == HUNGER[condition]
	if WATCH.has(condition):
		return _view.seat_watch(seat) == WATCH[condition]
	return DISPOSITION.has(condition) and _view.seat_disposition(seat) == DISPOSITION[condition]


## Marks the happening `condition` at `seat` as said, so it is not said again.
func spend(seat: int, condition: String) -> void:
	_disarm(seat, condition)


func _note_round(event: RoundEvent, live: bool) -> void:
	match event.type:
		RoundEvent.Type.ROUND_STARTED:
			_landlord = event.seat
			_holder = Seats.NONE
			_kept = _kept + 1 if event.seat == Seats.PLAYER else 0
		RoundEvent.Type.PLAYED:
			var pattern_type: Pattern.Type = event.pattern.type
			var is_bomb: bool = (
				pattern_type == Pattern.Type.BOMB or pattern_type == Pattern.Type.ROCKET
			)
			if live and is_bomb and event.seat == Seats.PLAYER and _last_play > Seats.PLAYER:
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
		var index: int = _armed[seat].find(condition)
		if index >= 0:
			_armed[seat].remove_at(index)
