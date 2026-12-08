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


## Stands board with tray on the cork, and offers at the right.
func _init(board: NoticeBoard, tray: CampaignTray, offers: Array[Control]) -> void:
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
