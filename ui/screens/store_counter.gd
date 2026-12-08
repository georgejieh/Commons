class_name StoreCounter
extends HBoxContainer
## What stands on a shop's counter (ADR 0044): the cork board the player's Cadres and
## Campaigns are pinned to, propped at the left, and at the right what is for sale there,
## each in its stand or on its easel, under "On the counter".

## The gap, in pixels, between the board and what is for sale, and between the Cadres and
## the Campaigns on the board.
const SPLIT: int = 8
## The gap, in pixels, between one thing for sale and the next, which their stands reach
## into.
const GAP: int = 12
## The gap, in pixels, between a heading and what is under it.
const HEAD_GAP: int = 4
## The least room, in pixels, between the foot of the tallest leaflet on the cork and the
## board's frame as painted (StoreRoom.board_frame), its groove and all: a leaflet with its
## red line under it reaches the tray's foot.
const LEAF_CLEAR: int = 6

## The cork board.
var own: PanelContainer = RoomKit.panel(
	RoomParts.BOARD, RoomShadow.Kind.STANDS, RoomKit.even(RoomKit.ROOM.board_inset)
)
## What is for sale on the counter.
var shelf: MarginContainer = MarginContainer.new()
## The Cadres' board on the cork.
var board: NoticeBoard
## The Campaigns' tray on the cork, Use and Cancel beside its leaflets.
var tray: CampaignTray


## Stands board with tray on the cork, and offers at the right.
func _init(cadres: NoticeBoard, campaigns: CampaignTray, offers: Array[Control]) -> void:
	board = cadres
	tray = campaigns
	add_to_group(SlipPlacer.LOW_ROW)
	add_theme_constant_override("separation", SPLIT)
	var held: VBoxContainer = VBoxContainer.new()
	held.add_theme_constant_override("separation", HEAD_GAP)
	held.add_child(RoomKit.on_scrap(ScreenKit.eyebrow(tr("store.shelf"))))
	held.add_child(board)
	var hung: MarginContainer = MarginContainer.new()
	hung.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var groove: float = RoomKit.ROOM.board_frame.w - RoomKit.ROOM.board_inset
	hung.add_theme_constant_override("margin_bottom", LEAF_CLEAR + ceili(maxf(groove, 0.0)))
	hung.add_child(tray)
	own.add_child(ScreenKit.row([held, hung], SPLIT))
	own.size_flags_vertical = Control.SIZE_SHRINK_END
	add_child(own)
	var on_counter: VBoxContainer = VBoxContainer.new()
	on_counter.add_theme_constant_override("separation", HEAD_GAP)
	var head: Label = RoomKit.on_scrap(ScreenKit.eyebrow(tr("store.counter")))
	head.add_to_group(SlipPlacer.KEEP_CLEAR)
	on_counter.add_child(head)
	on_counter.add_child(ScreenKit.row(offers, GAP))
	# The last easel reaches past its paper: it ends at the counter's end, the doorway's jamb.
	shelf.add_theme_constant_override("margin_right", ceili(CounterPanel.EASEL.z))
	shelf.add_child(on_counter)
	# What is for sale keeps to the counter's end, whatever room the board leaves it.
	shelf.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	shelf.size_flags_vertical = Control.SIZE_SHRINK_END
	add_child(shelf)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PARENTED and get_parent() is RoomColumn:
		(get_parent() as RoomColumn).counter_room.connect(fit_along)


## Fits the row into wide when it would run on past it. The bare cork gives first: the
## gaps between the Cadres' cards and along the Campaigns' tray narrow together, as far as
## NoticeBoard.LEAST_GAP; then the Cadres' cards shrink, keeping their shape. What is for
## sale and every word keep their size. With room enough the board stays as it was made.
func fit_along(wide: float) -> void:
	var slots: int = board.slot_count()
	# Along the tray: between its leaflets, and before Use and Cancel beside them.
	var steps: int = tray.campaign_count()
	var gaps: int = maxi(slots - 1, 0) + steps
	# Room for the cards and every gap on the cork: the row less all that is neither,
	# which is the same however the cork is narrowed.
	var room: float = (
		wide
		- get_combined_minimum_size().x
		+ board.get_combined_minimum_size().x
		+ tray.gap * steps
	)
	var cards: float = board.fitted_tile(slots, INF).x * slots
	var over: float = cards + NoticeBoard.GAP * gaps - room
	var gap: int = NoticeBoard.GAP
	if over > 0.0 and gaps > 0:
		gap = maxi(NoticeBoard.GAP - ceili(over / gaps), NoticeBoard.LEAST_GAP)
	var widest: float = INF
	if cards + gap * gaps > room and slots > 0:
		# Half a pixel over the whole width the cards take, which the card's size floors.
		widest = floorf((room - gap * gaps) / slots) + 0.5
	board.narrow(gap, widest)
	# A tray not yet set up has no leaflets, and nothing along it to narrow.
	if steps > 0 and not is_equal_approx(tray.gap, gap):
		tray.gap = gap
		tray.refresh()
