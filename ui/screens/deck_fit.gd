class_name DeckFit
extends RefCounted
## Layout of the deck sheet's cards. Each rank is a group with its cards fanned left to right
## so each card's left edge, where its marks are, shows; the private plot's cards form a last
## group. Groups sit in rows, with as many per row as gives the largest card scale that fits
## the room, up to full size. Below the least scale the cards keep that scale and the sheet
## scrolls.

## Card size at full scale, the same as on the swap board.
const CARD: Vector2 = SwapFit.CARD
## Step between a group's cards at full size, wide enough to show a card's marks.
const STEP: float = 46.0
## Most cards a group lays out at the full step; a larger group closes up to fit.
const GROUP_CARDS: int = 4
## Gap between groups in a row, at full scale, in pixels.
const GAP: float = 26.0
## Gap between rows of groups, in pixels.
const ROW_GAP: float = 14.0
## Group counts per row to try, largest first; the one giving the largest card scale wins.
const COLUMNS: Array[int] = [8, 7, 6, 5, 4]
## Least card scale; below it the cards keep this scale and the sheet scrolls.
const LEAST_SCALE: float = 0.6

## Scale the cards are drawn at.
var scale: float = 1.0
## Number of groups in a row.
var columns: int = 1
## Position of each group's first card, in the room's pixels.
var places: Array[Vector2] = []
## Step between each group's cards, in pixels; closed up for a group with more than
## GROUP_CARDS.
var steps: Array[float] = []
## Size the whole layout takes.
var size: Vector2 = Vector2.ZERO


## Lays out groups of `counts` cards in `room`, each under a name label `name_height` tall.
static func fit(counts: Array[int], room: Vector2, name_height: float) -> DeckFit:
	var best: DeckFit = null
	for count: int in COLUMNS:
		var layout: DeckFit = _at(counts, room, name_height, count)
		if best == null or layout.scale > best.scale:
			best = layout
	return best


## Returns the width of one group's slot at full size.
static func _slot_width() -> float:
	return CARD.x + (GROUP_CARDS - 1) * STEP


static func _at(
	counts: Array[int], room: Vector2, name_height: float, column_count: int
) -> DeckFit:
	var layout: DeckFit = DeckFit.new()
	layout.columns = column_count
	var rows: int = ceili(counts.size() / float(column_count))
	var width_scale: float = (room.x - (column_count - 1) * GAP) / (column_count * _slot_width())
	var room_height: float = room.y - rows * name_height - (rows - 1) * ROW_GAP
	var height_scale: float = room_height / (rows * CARD.y)
	layout.scale = clampf(minf(width_scale, height_scale), minf(LEAST_SCALE, width_scale), 1.0)
	var slot: Vector2 = Vector2(_slot_width(), CARD.y) * layout.scale
	for index: int in counts.size():
		var column: int = index % column_count
		var row: int = floori(index / float(column_count))
		var group_origin: Vector2 = Vector2(
			column * (slot.x + GAP), row * (name_height + slot.y + ROW_GAP)
		)
		layout.places.append(group_origin)
		var spread: float = _slot_width() - CARD.x
		var step: float = STEP if counts[index] <= GROUP_CARDS else spread / (counts[index] - 1)
		layout.steps.append(step * layout.scale)
	var used_columns: int = mini(column_count, counts.size())
	layout.size = Vector2(
		used_columns * slot.x + (used_columns - 1) * GAP, rows * (name_height + slot.y + ROW_GAP)
	)
	layout.size.y -= ROW_GAP
	return layout
