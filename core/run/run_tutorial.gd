class_name RunTutorial
extends RefCounted
## The tutorial's script for one run, held by the loop. It deals each round's authored deck,
## gives each villager seat its authored decisions (ScriptedVillager), sets the audit's faces
## and names the Denunciation the plot card purchase adds. Tutorial runs are never saved.

## The tutorial's authored decks, decisions and audit faces.
const SCRIPT: TutorialScript = preload("res://data/run/tutorial/arrival.tres")
## Meter table row the plot card's Denunciation goes through.
const DENUNCIATION_ROW: String = "tutorial_denunciation"

## Count of scripted villager faults: an illegal authored move or a script that ran out.
var faults: int = 0
## Called on every fault, in addition to counting it; the loop treats it as a refused action.
var on_fault: Callable = Callable()

var _script: TutorialScript
var _villagers: Array[ScriptedVillager] = []


## Attaches a scripted villager to each villager seat's config.
func _init(script: TutorialScript, configs: Array[BotConfig]) -> void:
	_script = script
	for seat: int in range(1, configs.size()):
		var villager: ScriptedVillager = ScriptedVillager.new(seat)
		villager.on_fault = _fault
		configs[seat].scripted = villager
		_villagers.append(villager)


## Returns the authored deal for `round_index` and sets each villager's decisions and the audit
## faces for it. A round past the script's end repeats the last round and counts as a fault.
func deal(round_index: int, audit: AuditParams, deck: Deck) -> DealResult:
	if round_index >= _script.rounds.size():
		push_error("The arrival has no round %d" % (round_index + 1))
		_fault()
		round_index = _script.rounds.size() - 1
	var authored: TutorialRound = _script.rounds[round_index]
	for index: int in _villagers.size():
		_villagers[index].start(authored.seats[index + 1])
	audit.shown_faces = authored.audit_faces.duplicate()
	var cards: Array[CardInstance] = []
	for deck_id: int in authored.deal:
		cards.append(deck.card(deck_id))
	return Dealer.deal_in_order(cards)


## Returns the Denunciation the plot card purchase adds.
func denunciation() -> int:
	return _script.denunciation


func _fault() -> void:
	faults += 1
	if on_fault.is_valid():
		on_fault.call()
