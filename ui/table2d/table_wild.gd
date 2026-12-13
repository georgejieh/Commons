class_name TableWild
extends RefCounted
## Shows the round's wild ranks at the table, driven by run events only: a WILD_RANKS event
## sets the ranks and a new deal clears them. A new wild rank gets a call-out, the rules
## strip lists them, wild cards in the hand and played by the player carry a ribbon, and a
## played stand-in names its rank. Villagers' wild cards land plain. It also holds the
## reading picker that Play opens when the chosen cards can be read more than one way.

## The slip that asks which reading to play when the chosen cards have more than one.
var picker: ReadingPicker = ReadingPicker.new()
## The ranks that are wild after the events played so far, in the order they were named.
var ranks: Array[int] = []

var _hand_view: HandView
var _pile: TrickPile
var _strip: DebuffStrip
var _moments: TableMoments
var _player: EventPlayer


## Adds the picker to `screen`, above everything else on the table.
func place(screen: Control) -> void:
	screen.add_child(picker)


## Connects the wild ranks to the hand, pile, rules strip, moments and event player, and
## gives `commands` and `input` the picker.
func setup(
	hand_view: HandView,
	pile: TrickPile,
	strip: DebuffStrip,
	moments: TableMoments,
	player: EventPlayer,
	commands: TableCommands,
	input: TableInput
) -> void:
	_hand_view = hand_view
	_pile = pile
	_strip = strip
	_moments = moments
	_player = player
	commands.picker = picker
	input.picker = picker


## Handles one event; with `quiet` (replay or skip) the ranks are kept but nothing is shown.
func on_event(event: RunEvent, quiet: bool) -> void:
	match event.type:
		RunEvent.Type.SET_STARTED, RunEvent.Type.DEALT:
			picker.close()
			_show([])
		RunEvent.Type.WILD_RANKS:
			_show(event.listed())
			if not quiet:
				_shout(event.value)


func _show(new_ranks: Array[int]) -> void:
	ranks = new_ranks
	_hand_view.mark_wild(new_ranks)
	_pile.wild_ranks = new_ranks.duplicate()
	_strip.wild_ranks = new_ranks.duplicate()


## "Sevens are wild" across the screen; with two ranks, the line under it names both.
func _shout(rank: int) -> void:
	var rank_list: Array[int] = [rank]
	var headline: String = ReadingText.wild_line(rank_list)
	var subline: String = tr("callout.wild.sub")
	if ranks.size() > 1:
		var fields: Dictionary = {"ranks": ReadingText.wild_line(ranks)}
		subline = tr("callout.wild.sub.two").format(fields)
	_player.hold(_moments.callout.shout(headline, Callout.Tier.CUT_IN, ScreenKit.RED, subline))
