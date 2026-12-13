class_name TableCampaigns
extends RefCounted
## The player's Campaigns at the table: a row of held leaflets under the left seat with a
## paperweight on the first and Use and Cancel buttons below, hidden while none is held. Also
## owns the Play on button at the opening and the layer that acts out each use. While a
## leaflet is armed, the action bar prompts what to choose and the hand selection belongs to
## the Campaign.

## Y position of the tray's top at 1920x1080, under the left seat. Its x position is the
## board's left line.
const TRAY_TOP: float = 358.0
## Meta key marking a leaflet the paperweight follows.
const WEIGHT_FOLLOWS: StringName = &"weight_follows"

## Tray of the held leaflets; hidden while none is held.
var tray: CampaignTray = CampaignTray.new()
## Layer that acts out each use of a Campaign.
var moments: CampaignMoments = CampaignMoments.new()
## The paperweight on the first leaflet; a toy that rocks when touched.
var paperweight: DeskToy = null

var _controller: RunController
var _hand: HandModel
var _actions: ActionBar
var _hand_view: HandView
var _table: TableMoments
var _player: EventPlayer
var _armed: int = -1


## Adds the tray, paperweight and moments layer to `screen`.
func place(screen: Control) -> void:
	screen.add_child(tray)
	tray.position = Vector2(TableDesk.left_line(), TRAY_TOP)
	# The paperweight rests on the first leaflet's top corner.
	var weight: TextureRect = RoomKit.thing(RoomParts.PAPERWEIGHT, TableDesk.DESK.weight_tall)
	screen.add_child(weight)
	paperweight = DeskToy.make(weight, ThingMotion.Kind.ROCK)
	var follow: Callable = func() -> void: _rest_weight.call_deferred(weight)
	tray.item_rect_changed.connect(follow)
	tray.visibility_changed.connect(follow)
	tray.refreshed.connect(follow)
	follow.call()
	screen.add_child(moments)
	moments.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Places `weight` on the first leaflet's top right corner, above the leaflet's first words
## and at least half on the paper. It shrinks when the words leave less room.
func _rest_weight(weight: TextureRect) -> void:
	weight.visible = tray.visible and tray.campaign_count() > 0
	if not weight.visible:
		return
	var leaflet: CampaignLeaflet = tray.leaflet(0)
	_follow(leaflet, weight)
	var leaflet_rect: Rect2 = leaflet.get_global_rect()
	var top: float = leaflet_rect.end.y
	for words: Rect2 in WordBox.all_in(leaflet):
		if words.has_area():
			top = minf(top, words.position.y)
	var desk: DeskTop = TableDesk.DESK
	var room: float = top - leaflet_rect.position.y - desk.weight_clear
	var weight_height: float = clampf(room * 2.0 - 2.0, desk.weight_tall / 2.0, desk.weight_tall)
	var texture_size: Vector2 = weight.texture.get_size()
	weight.custom_minimum_size = Vector2(
		weight_height * texture_size.x / texture_size.y, weight_height
	)
	weight.size = weight.custom_minimum_size
	var bottom_right: Vector2 = Vector2(
		leaflet_rect.end.x - desk.weight_clear, top - desk.weight_clear
	)
	var screen: Control = weight.get_parent() as Control
	var local_pos: Vector2 = screen.get_global_transform().affine_inverse() * bottom_right
	weight.position = local_pos - weight.size


## Re-places the paperweight whenever the first leaflet or its labels move. Connects once.
func _follow(leaflet: CampaignLeaflet, weight: TextureRect) -> void:
	if leaflet.has_meta(WEIGHT_FOLLOWS):
		return
	leaflet.set_meta(WEIGHT_FOLLOWS, true)
	var replace_weight: Callable = _rest_weight.bind(weight)
	leaflet.item_rect_changed.connect(replace_weight, CONNECT_DEFERRED)
	for words: Node in leaflet.find_children("*", "Label", true, false):
		(words as Label).item_rect_changed.connect(replace_weight, CONNECT_DEFERRED)


## Connects the tray and the Play on button to the run, hand, action bar, commands, event
## queue and moments, and shows the tray if a Campaign is held.
func setup(
	controller: RunController,
	hand: HandModel,
	hand_view: HandView,
	actions: ActionBar,
	commands: TableCommands,
	player: EventPlayer,
	table: TableMoments
) -> void:
	_controller = controller
	_hand = hand
	_hand_view = hand_view
	_actions = actions
	_player = player
	_table = table
	tray.show_empty = false
	tray.setup(controller)
	tray.visible = not controller.items.held_campaigns().is_empty()
	tray.selection = hand.selected_ids
	tray.changed.connect(_on_tray_changed.bind(commands))
	commands.campaign_prompt = _prompt
	actions.play_on.pressed.connect(_play_on)
	player.queued.connect(_hold_tray)


## Gives the moments layer the card pool, debuff strip and cards, and moves it to the front.
func attach(pool: CardPool, debuffs: DebuffStrip, cards: TableCards) -> void:
	moments.tray = tray
	moments.setup(_controller, _hand_view, pool, _player, _table, debuffs, cards)
	moments.move_to_front()


## Acts out `event`; if `quiet`, only applies its end state.
func on_event(event: RunEvent, quiet: bool) -> void:
	moments.on_event(event, quiet)


## Refreshes the tray's usable Campaigns and the Play on button once the queue has drained.
func refresh() -> void:
	tray.enabled = _player.is_idle()
	# Set visibility first, because the left column reads it when the tray refreshes.
	tray.visible = not _controller.items.held_campaigns().is_empty()
	tray.refresh()
	_actions.show_opening(_controller.awaiting() == RunController.AWAIT_OPENING)


## Returns the prompt line text while a Campaign is armed or the opening waits.
func _prompt() -> String:
	var prompt_text: String = tray.prompt()
	if prompt_text.is_empty() and _controller.awaiting() == RunController.AWAIT_OPENING:
		return tr("campaign.opening")
	return prompt_text


func _play_on() -> void:
	tray.disarm()
	_actions.show_opening(false)
	_controller.begin_round()


## Disables the tray while the table acts out events.
func _hold_tray() -> void:
	tray.enabled = false


## Clears the hand selection when a Campaign is armed or disarmed.
func _on_tray_changed(commands: TableCommands) -> void:
	if tray.armed_slot() != _armed:
		_armed = tray.armed_slot()
		_hand.clear()
	commands.refresh()
