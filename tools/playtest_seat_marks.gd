extends WalkBase
## Playtest frames of the household marks on the seat cards. The marks are forced because the
## demo has no village: each state, the left card without a placard and the right with the
## landlord's placard, the fullest pair, and a hovered mark showing its tooltip.
## The cards are restored afterwards.

## Per frame: its name, then the hunger and watch levels shown on the left card and the right.
const STATES: Array[Array] = [
	["table_seat_marks_hungry_watched", [1, 0], [0, 1]],
	["table_seat_marks_starving_marked", [2, 0], [0, 2]],
	["table_seat_marks_both", [1, 1], [2, 2]],
]


## Takes every frame of the marks, then restores the cards.
func frames(table: Node) -> void:
	var seats: Dictionary = member(table, "seats")
	var right: Object = seats[Seats.RIGHT]
	# One placard, on the right card. The round may have left one on the left card, so set the
	# left card as the player's teammate of the right card's landlord.
	right.call("set_role", true, false)
	var left: Object = seats[Seats.LEFT]
	left.call("set_role", false, true)
	for row: Array in STATES:
		for seat: int in [Seats.LEFT, Seats.RIGHT]:
			var shown: Array = row[1] if seat == Seats.LEFT else row[2]
			var marks: Object = member(seats[seat], "marks")
			marks.call("show_marks", shown[0], shown[1], true)
		await _frames(30)
		await _shot(row[0])
	var ration: Control = member(member(right, "marks"), "ration")
	await _mouse_move(ration.get_global_rect().get_center(), 0)
	await _frames(90)
	await _shot("table_seat_mark_tip")
	await _mouse_move(Vector2(60, 1040), 0)
	var row_of_seats: Object = member(table, "seat_row")
	row_of_seats.call("refresh", _controller(), member(table, "moments"))
	await _frames(4)
