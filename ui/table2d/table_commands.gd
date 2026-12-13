class_name TableCommands
extends RefCounted
## Sends the player's commands from the table to the run controller: plays, passes, bids,
## declared need, hints and the sort toggle. Keeps the action bar's text and buttons in step
## with the hand and turn. Every press asks `gate` first; a refused press does nothing.

## Run states in which the player can act, and the prompt slip is raised.
const ASKS: Array[int] = [
	RunController.AWAIT_PLAY, RunController.AWAIT_BID, RunController.AWAIT_OPENING
]

## Returns the prompt text to show instead of the hand's reading while sitting out, or "" to
## keep the reading. Checked before campaign_prompt.
var sit_out_prompt: Callable = Callable()
## Returns the prompt text to show instead of the hand's reading for an armed Campaign or
## the opening, or "" to keep the reading. Checked after sit_out_prompt.
var campaign_prompt: Callable = Callable()
## Called with an action's name and detail before it is sent; returning false refuses it.
## When unset, every action is allowed.
var gate: Callable = Callable()
## Opens the rules card.
var open_rules: Callable = Callable()
## Asks which reading to play when the selected cards can be played more than one way. When
## unset, the strongest reading is played.
var picker: ReadingPicker = null:
	set = _set_picker

var _controller: RunController
var _hand: HandModel
var _hand_view: HandView
var _actions: ActionBar
var _need_panel: NeedPanel
var _player: EventPlayer
var _names: Dictionary[int, String] = {}
## The cards the open picker plays.
var _picking: Array[int] = []
## True while the player can act on the prompt: their turn, the bid or the opening.
var _acting: bool = false


## Connects the action bar, need panel, hand and event queue to the run controller.
func setup(
	controller: RunController,
	hand: HandModel,
	hand_view: HandView,
	actions: ActionBar,
	need_panel: NeedPanel,
	player: EventPlayer
) -> void:
	_controller = controller
	_hand = hand
	_hand_view = hand_view
	_actions = actions
	_need_panel = need_panel
	_player = player
	hand.changed.connect(refresh)
	player.queued.connect(refresh)
	actions.play.pressed.connect(_on_play)
	actions.pass_turn.pressed.connect(_on_pass)
	actions.hint.pressed.connect(_on_hint)
	actions.sort.pressed.connect(_toggle_sort)
	actions.rules.pressed.connect(_on_rules)
	actions.call_landlord.pressed.connect(_on_bid.bind(true))
	actions.decline.pressed.connect(_on_bid.bind(false))
	need_panel.declared.connect(_on_need)
	_show_sort()


## Sets the seats' names, used to say who holds the landlord seat during a grab.
func set_names(names: Dictionary[int, String]) -> void:
	_names = names


## Updates the buttons and reading for the turn, bid or selection, and raises the prompt
## slip only while the player can act.
func refresh() -> void:
	var my_turn: bool = _player.is_idle() and _controller.awaiting() == RunController.AWAIT_PLAY
	var was_play_disabled: bool = _actions.play.disabled
	# Keep the spectacles open while the hint's cards are the ones raised.
	_actions.hint.hold(ThingMotion.Kind.SPECTACLES, _hand.hint_reading() != null)
	_actions.play.disabled = not (my_turn and _hand.can_play())
	# Pulse the Play button when a selection becomes playable.
	if was_play_disabled and not _actions.play.disabled:
		UiMotion.pulse(_actions.play)
	_actions.pass_turn.disabled = not (my_turn and _hand.can_pass())
	var sit_text: String = sit_out_prompt.call() if sit_out_prompt.is_valid() else ""
	_stand_prompt(sit_text.is_empty())
	var prompt_text: String = sit_text
	if prompt_text.is_empty() and campaign_prompt.is_valid():
		prompt_text = campaign_prompt.call()
	if not prompt_text.is_empty():
		# The selection belongs to the Campaign while one is armed, so it cannot be played.
		_actions.play.disabled = true
		_actions.pass_turn.disabled = true
		_actions.say(prompt_text, Keywords.tip(prompt_text))
		return
	if _controller.awaiting() == RunController.AWAIT_BID:
		_show_bid()
		return
	var text: String = tr(_hand.label_key())
	var preview: PlayPreview = _hand.preview()
	if preview != null and preview.score > 0.0:
		text = (
			tr("hand.sum")
			. format(
				{
					"type": text,
					# The hand type goes on its own line; the string joins the total to Zeal so
					# it never wraps onto a line alone.
					"break": "\n",
					"grain": Strings.score(preview.grain),
					"rate": Strings.factor(preview.rate),
					"zeal": Strings.factor(preview.zeal),
					"total": Strings.score(preview.score),
				}
			)
		)
		# Show a debuff's cut as a last factor so the sum adds up.
		var percent: int = ScoreTally.scale_percent(
			preview.grain, preview.rate, preview.zeal, preview.score
		)
		if percent != ScoreTally.WHOLE:
			text += " " + tr("hand.scaled").format({"percent": percent})
	_actions.say(text, Keywords.tip(text))


## Raises the prompt slip only while its action can be done now (`free`: the player is not
## sitting out): not while events play, a sheet waits or another seat plays. When a turn
## begins, focus is dropped so it starts in the same place each time.
func _stand_prompt(free: bool) -> void:
	var acting: bool = free and _player.is_idle() and _controller.awaiting() in ASKS
	if acting and not _acting:
		PointerFocus.drop_within(_actions)
	_acting = acting
	_actions.show_prompt(acting)


## Shows the bid prompt: calling opens the seat for free; a grab takes it from the holder.
func _show_bid() -> void:
	var holder: int = _controller.table.bid_holder()
	var is_grabbing: bool = holder != Seats.NONE
	_actions.call_landlord.text = tr("action.grab" if is_grabbing else "action.call")
	var prompt: String = tr("table.bid_prompt")
	if is_grabbing:
		var holder_name: String = _names.get(holder, "")
		var cost: int = _controller.figures.grab_cost()
		prompt = tr("table.grab_prompt").format({"name": holder_name, "cost": cost})
	_actions.say(prompt, tr("table.bid_tip"))


## Sends the selected cards as a play. Cards playable more than one way open the reading
## picker, unless they are the hint's, which plays the hinted reading.
func _on_play() -> void:
	var ids: Array[int] = _hand.selected_ids()
	if not _allowed("play", ids):
		return
	var reading: Pattern = _hand.hint_reading()
	if reading == null and picker != null:
		var readings: Array[Pattern] = _controller.table.readings_for(ids)
		if readings.size() > 1:
			_picking = ids
			picker.open(readings, _hand_view.selection_rect())
			return
	_send_play(ids, reading)


func _send_play(ids: Array[int], reading: Pattern) -> void:
	if _controller.play(ids, reading) == RunController.OK:
		_hand.clear()
	refresh()


## Plays the cards the picker was opened on as the chosen `reading`.
func _on_picked(reading: Pattern) -> void:
	var ids: Array[int] = _picking
	_picking = []
	_send_play(ids, reading)


func _set_picker(value: ReadingPicker) -> void:
	picker = value
	if picker != null:
		picker.chosen.connect(_on_picked)
		picker.closed.connect(func() -> void: _picking = [])


## Sends a pass. If the pass is refused (Night Shift), stamps the Pass button, shows the
## reason, and the turn stays the player's.
func _on_pass() -> void:
	if not _allowed("pass"):
		return
	var refusal: String = _controller.table.pass_refusal()
	if not refusal.is_empty():
		_actions.say(tr(refusal), tr(refusal))
		UiMotion.stamp(_actions.pass_turn)
		return
	_controller.pass_turn()
	_hand.clear()
	refresh()


func _on_bid(claim: bool) -> void:
	if not _allowed("bid_call" if claim else "bid_pass"):
		return
	_actions.show_bidding(false)
	_controller.bid(claim)
	refresh()


func _on_need(need: int) -> void:
	if not _allowed("need", need):
		return
	_need_panel.visible = false
	_controller.declare_need(need)
	refresh()


## Cycles the sort mode (rank, suit, groups) and shows it on the button.
func _toggle_sort() -> void:
	if not _allowed("sort"):
		return
	var next_mode: int = (_hand_view.sort_mode + 1) % HandView.Sort.size()
	_hand_view.set_sort(next_mode as HandView.Sort)
	_show_sort(true)


## Sets the hand's sort mode, such as when the table is rebuilt at a new text size.
func set_sort(mode: HandView.Sort) -> void:
	_hand_view.set_sort(mode)
	_show_sort()


## Shows the current sort mode on the button's label and face; `turned` animates the flip.
func _show_sort(turned: bool = false) -> void:
	_actions.show_sort(_hand_view.sort_mode, turned)
	var mode: String = tr(HandView.SORT_KEYS[_hand_view.sort_mode])
	_actions.sort.text = tr("action.sort_by").format({"mode": mode})
	_actions.sort.tooltip_text = tr("action.sort_tip").format({"mode": mode})


## Selects the play a Medium villager would make, with its reading, and highlights it.
func _on_hint() -> void:
	if _controller.awaiting() != RunController.AWAIT_PLAY or not HintSetting.shown():
		return
	if not _allowed("hint"):
		return
	var ids: Array[int] = _hand.take_hint()
	_hand_view.show_hint(ids)
	if ids.is_empty():
		_actions.say(tr("hand.hint.pass"), _actions.reading.tooltip_text)


func _on_rules() -> void:
	if _allowed("rules") and open_rules.is_valid():
		open_rules.call()


func _allowed(action: String, detail: Variant = null) -> bool:
	return not gate.is_valid() or bool(gate.call(action, detail))
