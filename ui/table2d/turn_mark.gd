class_name TurnMark
extends Control
## The soft gold glow behind the sheet of the villager whose turn it is, so whose turn it
## is reads at a glance, not only in the wind-up's swell: the game's one mark for "look
## here", the same glow as a thing in the shop under the hand (RoomGlow), standing out
## round the sheet's own ragged edge and lighter than the dark table, so it reads in
## grayscale. It lies under the seats and draws nothing over a sheet, so a sheet's printed
## border is the same in every state. It follows the events as the table plays them: a bid,
## a play or a pass hands the turn on, a round's start gives it to the landlord, a won
## trick to its winner, and when the queue drains it rests where the run waits, on a
## villager still deciding. On the player's own turn no seat is marked: the action
## column's prompt and its live Play say it is theirs. It never takes a click.

## The seed of the glow's unevenness, so the same frame is drawn every time.
const SEED: int = 6151

## The seat marked now, or Seats.NONE.
var seat: int = Seats.NONE

var _seats: Dictionary[int, SeatPanel] = {}
var _controller: RunController


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	material = RoomGlow.shared()
	visible = false


## Follows the events player plays, for the seats shown.
func setup(
	seats: Dictionary[int, SeatPanel], player: EventPlayer, controller: RunController
) -> void:
	_seats = seats
	_controller = controller
	player.played.connect(on_event)
	player.winding.connect(func(event: RunEvent) -> void: mark(event.round_event.seat))
	player.drained.connect(drained)
	# A seat's sheet grows and shrinks with its intel line; the glow keeps to it.
	for panel: SeatPanel in seats.values():
		panel.resized.connect(func() -> void: mark(seat))


## Hands the turn on as one event shows it.
func on_event(event: RunEvent) -> void:
	match event.type:
		RunEvent.Type.BID:
			mark(Seats.next(event.seat))
		RunEvent.Type.SET_STARTED, RunEvent.Type.DEALT, RunEvent.Type.SET_ENDED:
			mark(Seats.NONE)
		RunEvent.Type.ROUND:
			_on_round(event.round_event)


## When the queue has drained, the turn is the player's or a villager still deciding.
func drained() -> void:
	if _controller.awaiting() != RunController.AWAIT_VILLAGER:
		mark(Seats.NONE)
		return
	var view: SeatView = _controller.table.seat_view()
	mark(view.public.seat_to_act if view != null else Seats.NONE)


## Marks a villager's seat, or none for the player's seat or Seats.NONE.
func mark(at: int) -> void:
	seat = at if _seats.has(at) else Seats.NONE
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


## The sheet's own shape a few times round itself, through the glow's material.
func _draw() -> void:
	var paper: StyleBoxTexture = _seats[seat].get_theme_stylebox("panel") as StyleBoxTexture
	if paper == null or paper.texture == null:
		return
	var to: RID = get_canvas_item()
	var texture: RID = paper.texture.get_rid()
	var source: Rect2 = Rect2(Vector2.ZERO, paper.texture.get_size())
	var near: Vector2 = Vector2(paper.texture_margin_left, paper.texture_margin_top)
	var far: Vector2 = Vector2(paper.texture_margin_right, paper.texture_margin_bottom)
	var stretch: RenderingServer.NinePatchAxisMode = RenderingServer.NINE_PATCH_STRETCH
	for copy: Vector3 in RoomGlow.copies_for(SEED):
		var at: Rect2 = Rect2(Vector2(copy.x, copy.y), size)
		RenderingServer.canvas_item_add_nine_patch(
			to, at, source, texture, near, far, stretch, stretch, true, Color(1, 1, 1, copy.z)
		)
