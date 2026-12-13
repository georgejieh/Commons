class_name StoreCounter
extends HBoxContainer
## A shop's counter: the cork board of the player's Cadres and Campaigns at the left, and
## the items for sale at the right under "On the counter".

## Gap in pixels between the board and the items for sale, and between the Cadres and the
## Campaigns on the board.
const SPLIT: int = 8
## Gap in pixels between one item for sale and the next.
const GAP: int = 12
## Gap in pixels between a heading and what is under it.
const HEAD_GAP: int = 4
## Minimum space in pixels between the bottom of the tallest leaflet and the board's
## painted frame (StoreRoom.board_frame), groove included.
const LEAF_CLEAR: int = 6

## The cork board panel.
var own: PanelContainer = RoomKit.panel(
	RoomParts.BOARD, RoomShadow.Kind.STANDS, RoomKit.even(RoomKit.ROOM.board_inset)
)
## Container for the items for sale.
var shelf: MarginContainer = MarginContainer.new()
## The Cadres' board.
var board: NoticeBoard
## The Campaigns' tray, with Use and Cancel beside its leaflets.
var tray: CampaignTray


## Builds the counter with `cadres` and `campaigns` on the cork and `offers` at the right.
func _init(cadres: NoticeBoard, campaigns: CampaignTray, offers: Array[Control]) -> void:
	board = cadres
	tray = campaigns
	add_to_group(SlipPlacer.LOW_ROW)
	add_theme_constant_override("separation", SPLIT)
	var held: VBoxContainer = VBoxContainer.new()
	held.add_theme_constant_override("separation", HEAD_GAP)
	held.add_child(RoomKit.on_scrap(ScreenKit.eyebrow(tr("store.shelf"))))
	held.add_child(board)
	var tray_holder: MarginContainer = MarginContainer.new()
	tray_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var groove: float = RoomKit.ROOM.board_frame.w - RoomKit.ROOM.board_inset
	tray_holder.add_theme_constant_override("margin_bottom", LEAF_CLEAR + ceili(maxf(groove, 0.0)))
	tray_holder.add_child(tray)
	own.add_child(ScreenKit.row([held, tray_holder], SPLIT))
	own.size_flags_vertical = Control.SIZE_SHRINK_END
	add_child(own)
	var on_counter: VBoxContainer = VBoxContainer.new()
	on_counter.add_theme_constant_override("separation", HEAD_GAP)
	var head: Label = RoomKit.on_scrap(ScreenKit.eyebrow(tr("store.counter")))
	head.add_to_group(SlipPlacer.KEEP_CLEAR)
	on_counter.add_child(head)
	on_counter.add_child(ScreenKit.row(offers, GAP))
	# The last easel extends past its paper; the margin ends it at the counter's end.
	shelf.add_theme_constant_override("margin_right", ceili(CounterPanel.EASEL.z))
	shelf.add_child(on_counter)
	# Items for sale stay at the counter's right end whatever room the board leaves.
	shelf.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	shelf.size_flags_vertical = Control.SIZE_SHRINK_END
	add_child(shelf)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PARENTED and get_parent() is RoomColumn:
		(get_parent() as RoomColumn).counter_room.connect(fit_along)


## Fits the row into `max_width` if it is wider. First the gaps between the Cadres' cards
## and along the tray narrow down to NoticeBoard.LEAST_GAP; then the Cadre cards shrink,
## keeping their shape. Items for sale and text keep their size.
func fit_along(max_width: float) -> void:
	var slots: int = board.slot_count()
	# Gaps along the tray: between its leaflets, and before Use and Cancel.
	var leaflets: int = tray.campaign_count()
	var gaps: int = maxi(slots - 1, 0) + leaflets
	# Space for the cards and gaps on the cork: the row minus everything else, which stays
	# the same however the cork is narrowed.
	var room: float = (
		max_width
		- get_combined_minimum_size().x
		+ board.get_combined_minimum_size().x
		+ tray.gap * leaflets
	)
	var cards: float = board.fitted_tile(slots, INF).x * slots
	var overflow: float = cards + NoticeBoard.GAP * gaps - room
	var gap: int = NoticeBoard.GAP
	if overflow > 0.0 and gaps > 0:
		gap = maxi(NoticeBoard.GAP - ceili(overflow / gaps), NoticeBoard.LEAST_GAP)
	var max_card_width: float = INF
	if cards + gap * gaps > room and slots > 0:
		# Add half a pixel, since the card's size is floored.
		max_card_width = floorf((room - gap * gaps) / slots) + 0.5
	board.narrow(gap, max_card_width)
	# A tray not yet set up has no leaflets to narrow.
	if leaflets > 0 and not is_equal_approx(tray.gap, gap):
		tray.gap = gap
		tray.refresh()
