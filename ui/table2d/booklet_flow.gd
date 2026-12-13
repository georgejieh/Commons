class_name BookletFlow
extends RefCounted
## Lays the Rules booklet's parts onto pages. Each part starts on the left page of a new
## spread and each group of blocks on a new page; a full page runs onto the next at the same
## text size. An evenly laid part is split between its two pages where their heights are
## closest, and a heading never ends a page.

## Meta on a block that is a heading, which never ends a page.
const HEADING: StringName = &"booklet_heading"

## The laid spreads: a left page and, if any, a right page.
var spreads: Array[Array] = []
## Index of the spread each part starts on.
var starts: Array[int] = []
## Vertical offset of each left page's lines, below the running head, in pixels.
var left_top: float = 0.0
var _book: Control
var _desk: DeskTop = TableDesk.DESK


func _init(book: Control) -> void:
	_book = book


## Width of a page's lines.
func measure() -> float:
	return _book.size.x / 2.0 - _desk.page_margin.x - _desk.page_margin.z


## Height available for a page's lines; a left page loses the running head's height.
func room(page: Control) -> float:
	var whole: float = _book.size.y - _desk.page_margin.y - _desk.page_margin.w
	return whole - (left_top if page.position.x < _book.size.x / 2.0 else 0.0)


## Lays a part: each group starts on its own page, the first on a new spread's left page.
## With `even`, or when the left page would be under a third full, the first spread's pages
## are balanced by height.
func lay_part(groups: Array[Array], even: bool) -> void:
	starts.append(spreads.size())
	for index: int in groups.size():
		var page: VBoxContainer = _new_page(index == 0)
		for block: Control in groups[index]:
			page.add_child(block)
			var page_height: float = page.get_combined_minimum_size().y
			if page_height > room(page) and page.get_child_count() > 1:
				page.remove_child(block)
				page = _new_page()
				page.add_child(block)
	var first_spread: Array = spreads[starts.back()]
	var left: Control = first_spread[0]
	if even or left.get_combined_minimum_size().y < room(left) / 3.0:
		_even(first_spread)


## Moves blocks across a spread's page break while that brings the page heights closer,
## keeping the left page within its room and not ending it on a heading.
func _even(spread: Array) -> void:
	if spread.size() < 2:
		spread.append(_page_for(true))
	var left: VBoxContainer = spread[0]
	var right: VBoxContainer = spread[1]
	while true:
		var gap: float = _tall(left) - _tall(right)
		if gap > 0.0 and left.get_child_count() > 1:
			var foot_block: Control = left.get_child(left.get_child_count() - 1)
			if not _better(left, right, foot_block, false, absf(gap)):
				break
		elif gap < 0.0 and right.get_child_count() > 1:
			var top_block: Control = right.get_child(0)
			if not _better(right, left, top_block, true, absf(gap)):
				break
		else:
			break
	# A heading left at the foot of the left page moves over with what it heads.
	while left.get_child_count() > 1:
		var bottom_block: Control = left.get_child(left.get_child_count() - 1)
		if not bottom_block.has_meta(HEADING):
			break
		_move(left, right, bottom_block, false)


## Moves `block` to the other page and keeps it there if the height difference drops below
## `previous_gap` and the target page fits; otherwise moves it back.
func _better(
	from: VBoxContainer, to: VBoxContainer, block: Control, onto_end: bool, previous_gap: float
) -> bool:
	_move(from, to, block, onto_end)
	var new_gap: float = absf(_tall(from) - _tall(to))
	if new_gap < previous_gap and _tall(to) <= room(to):
		return true
	_move(to, from, block, not onto_end)
	return false


func _move(from: VBoxContainer, to: VBoxContainer, block: Control, onto_end: bool) -> void:
	from.remove_child(block)
	to.add_child(block)
	if not onto_end:
		to.move_child(block, 0)


func _tall(page: VBoxContainer) -> float:
	return page.get_combined_minimum_size().y if page.get_child_count() > 0 else 0.0


## Returns the next page: the right page of the current spread or the left page of a new
## one. `fresh` forces a new spread.
func _new_page(fresh: bool = false) -> VBoxContainer:
	var spread: Array = [] if spreads.is_empty() else spreads.back()
	if fresh or spreads.is_empty() or spread.size() == 2:
		spread = []
		spreads.append(spread)
	var page: VBoxContainer = _page_for(spread.size() == 1)
	spread.append(page)
	return page


func _page_for(right: bool) -> VBoxContainer:
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override("separation", _desk.paragraph)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin: Vector4 = _desk.page_margin
	var half: float = _book.size.x / 2.0
	page.position = (
		Vector2(half + margin.z, margin.y) if right else Vector2(margin.x, margin.y + left_top)
	)
	page.size = Vector2(measure(), 0.0)
	_book.add_child(page)
	return page
