class_name TurnMark
extends Control
## A gold glow (RoomGlow) behind the seat panel of the villager whose turn it is. It follows
## the table's events, rests on a villager still deciding when the queue drains, and marks no
## seat on the player's own turn. It ignores mouse input.

## Seed for the glow's irregular outline, so the same frame is always drawn.
const SEED: int = 6151

## The seat marked now, or Seats.NONE.
var seat: int = Seats.NONE

var _seats: Dictionary[int, SeatPanel] = {}
var _controller: RunController


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	material = RoomGlow.shared()
	visible = false


## Follows the events `player` plays, for the given `seats`.
func setup(
	seats: Dictionary[int, SeatPanel], player: EventPlayer, controller: RunController
) -> void:
	_seats = seats
	_controller = controller
	player.played.connect(on_event)
	player.winding.connect(func(event: RunEvent) -> void: mark(event.round_event.seat))
	player.drained.connect(drained)
	# A seat's card grows and shrinks with its intel line; the glow follows it.
	for panel: SeatPanel in seats.values():
		panel.resized.connect(func() -> void: mark(seat))


## Moves the mark as `event` shows the turn passing.
func on_event(event: RunEvent) -> void:
	match event.type:
		RunEvent.Type.BID:
			mark(Seats.next(event.seat))
		RunEvent.Type.SET_STARTED, RunEvent.Type.DEALT, RunEvent.Type.SET_ENDED:
			mark(Seats.NONE)
		RunEvent.Type.ROUND:
			_on_round(event.round_event)


## Marks the villager still deciding once the queue has drained, or no seat on the player's turn.
func drained() -> void:
	if _controller.awaiting() != RunController.AWAIT_VILLAGER:
		mark(Seats.NONE)
		return
	var view: SeatView = _controller.table.seat_view()
	mark(view.public.seat_to_act if view != null else Seats.NONE)


## Marks a villager's seat; the player's seat or Seats.NONE clears the mark.
func mark(target_seat: int) -> void:
	seat = target_seat if _seats.has(target_seat) else Seats.NONE
	visible = seat != Seats.NONE
	if not visible:
		return
	var panel: SeatPanel = _seats[seat]
	position = panel.position
	size = panel.size
	queue_redraw()


func _on_round(event: RoundEvent) -> void:
	match event.type:
		RoundEvent.Type.ROUND_STARTED, RoundEvent.Type.TRICK_WON:
			mark(event.seat)
		RoundEvent.Type.PLAYED, RoundEvent.Type.PASSED:
			mark(Seats.next(event.seat))
		RoundEvent.Type.ROUND_ENDED:
			mark(Seats.NONE)


## Draws offset copies of the card's shape through the glow's material.
func _draw() -> void:
	var card_box: RoomBox = _seats[seat].card.get_theme_stylebox("panel") as RoomBox
	if card_box == null:
		return
	var card_height: float = _seats[seat].card.size.y
	for copy: Vector3 in RoomGlow.copies_for(SEED):
		var copy_rect: Rect2 = Rect2(Vector2(copy.x, copy.y), Vector2(size.x, card_height))
		card_box.draw_shape(get_canvas_item(), copy_rect, Color(1, 1, 1, copy.z))
