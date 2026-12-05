class_name TableCampaigns
extends RefCounted
## The player's Campaigns at the table (ADR 0021): the held leaflets at full size in a row
## on the desk glass under the left seat, held down by a stone paperweight (ADR 0046),
## with Use and Cancel under them, clear of the brigade notice, the trick, the hand, the
## buttons and the prompt line, and not shown at all while none is held; the Play on
## button at the opening before the first play; and the layer that acts each use out.
## While a leaflet is armed the action bar's reading says what to choose, and
## the hand's selection is the Campaign's.

## Where the tray's top left corner sits at 1920x1080: under the left seat, which ends at
## y 354, left of the trick, which starts at x 470, with its buttons above the notice at
## y 622. Three leaflets end by x 460.
const TRAY_AT: Vector2 = Vector2(78, 358)
## Meta on a leaflet the paperweight follows.
const WEIGHT_FOLLOWS: StringName = &"weight_follows"

## The tray of the held leaflets; hidden while none is held.
var tray: CampaignTray = CampaignTray.new()
## The layer that acts out each use of a Campaign.
var moments: CampaignMoments = CampaignMoments.new()
## The stone paperweight on the leaflets, a toy that rocks when touched.
var paperweight: DeskToy = null

var _controller: RunController
var _hand: HandModel
var _actions: ActionBar
var _hand_view: HandView
var _table: TableMoments
var _player: EventPlayer
var _armed: int = -1


## Puts the tray and the moments layer on the table.
func place(screen: Control) -> void:
	screen.add_child(tray)
	tray.position = TRAY_AT
	# The stone paperweight holds the first leaflet to the glass by its top corner (ADR 0046).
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


## The paperweight on the first leaflet's top right corner, more than half of it on the
## leaflet and its foot above the leaflet's first words; smaller than it stands where the
## words leave it less room, never so small that less than half of it lies on the paper.
func _rest_weight(weight: TextureRect) -> void:
	weight.visible = tray.visible and tray.campaign_count() > 0
	if not weight.visible:
		return
	var leaflet: CampaignLeaflet = tray.leaflet(0)
	_follow(leaflet, weight)
	var slip: Rect2 = leaflet.get_global_rect()
	var top: float = slip.end.y
	for words: Rect2 in WordBox.all_in(leaflet):
		if words.has_area():
			top = minf(top, words.position.y)
	var desk: DeskTop = TableDesk.DESK
	var room: float = top - slip.position.y - desk.weight_clear
	var tall: float = clampf(room * 2.0 - 2.0, desk.weight_tall / 2.0, desk.weight_tall)
	var shape: Vector2 = weight.texture.get_size()
	weight.custom_minimum_size = Vector2(tall * shape.x / shape.y, tall)
	weight.size = weight.custom_minimum_size
	var foot: Vector2 = Vector2(slip.end.x - desk.weight_clear, top - desk.weight_clear)
	var screen: Control = weight.get_parent() as Control
	var at: Vector2 = screen.get_global_transform().affine_inverse() * foot
	weight.position = at - weight.size


## Lays the paperweight again whenever the first leaflet or its words move, once.
func _follow(leaflet: CampaignLeaflet, weight: TextureRect) -> void:
	if leaflet.has_meta(WEIGHT_FOLLOWS):
		return
	leaflet.set_meta(WEIGHT_FOLLOWS, true)
	var again: Callable = _rest_weight.bind(weight)
	leaflet.item_rect_changed.connect(again, CONNECT_DEFERRED)
	for words: Node in leaflet.find_children("*", "Label", true, false):
		(words as Label).item_rect_changed.connect(again, CONNECT_DEFERRED)


## Wires the tray and the Play on button to the run, the hand, the action bar, the commands, the
## event queue and the table's moments, and shows the tray if a Campaign is held.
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


## Hands the moments layer the table's card pool, debuff strip and cards, and puts it in
## front.
func attach(pool: CardPool, debuffs: DebuffStrip, cards: TableCards) -> void:
	moments.tray = tray
	moments.setup(_controller, _hand_view, pool, _player, _table, debuffs, cards)
	moments.move_to_front()


## Acts out one event; quiet ones only leave their end state.
func on_event(event: RunEvent, quiet: bool) -> void:
	moments.on_event(event, quiet)


## Once the queue has drained: the tray shows what can be used now, and the opening
## shows Play on.
func refresh() -> void:
	tray.enabled = _player.is_idle()
	# Shown or hidden first, so the left column, which follows the tray's refresh, reads it.
	tray.visible = not _controller.items.held_campaigns().is_empty()
	tray.refresh()
	_actions.show_opening(_controller.awaiting() == RunController.AWAIT_OPENING)


## The prompt line's text while a Campaign is armed or the opening waits.
func _prompt() -> String:
	var asked: String = tray.prompt()
	if asked.is_empty() and _controller.awaiting() == RunController.AWAIT_OPENING:
		return tr("campaign.opening")
	return asked


func _play_on() -> void:
	tray.disarm()
	_actions.show_opening(false)
	_controller.begin_round()


## Nothing is armed while the table acts events out.
func _hold_tray() -> void:
	tray.enabled = false


## Arming or disarming starts the selection afresh, so neither leaves a choice behind.
func _on_tray_changed(commands: TableCommands) -> void:
	if tray.armed_slot() != _armed:
		_armed = tray.armed_slot()
		_hand.clear()
	commands.refresh()
