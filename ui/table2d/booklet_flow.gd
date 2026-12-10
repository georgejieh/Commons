class_name BookletFlow
extends RefCounted
## Lays the Rules booklet's parts onto its pages (ADR 0046). Each part starts on the left
## page of a spread of its own, and each of its groups of blocks on a page of its own; a
## page that is full runs onto the next, never drawn smaller (ADR 0034). A part laid evenly
## is broken between its two pages at the paragraph that leaves them nearest one height,
## so neither page of a spread stands nearly empty; a heading never ends a page.

## Meta on a block that is a heading, which never ends a page.
const HEADING: StringName = &"booklet_heading"

## The spreads laid, each a left page and, if any, a right one.
var spreads: Array[Array] = []
## The spread each part starts on.
var starts: Array[int] = []
## How far down each left page its lines start, under the running head, in pixels.
var left_top: float = 0.0
var _book: Control
var _desk: DeskTop = TableDesk.DESK


func _init(book: Control) -> void:
	_book = book


## How wide a page's lines run.
func measure() -> float:
	return _book.size.x / 2.0 - _desk.page_margin.x - _desk.page_margin.z


## How tall a page's lines may stand: a left page's less the running head over it.
func room(page: Control) -> float:
	var whole: float = _book.size.y - _desk.page_margin.y - _desk.page_margin.w
	return whole - (left_top if page.position.x < _book.size.x / 2.0 else 0.0)


## Lays a part: each group from a page of its own, the first from a new spread's left page.
## even breaks the part's first spread where its two pages stand nearest one height; a
## short part shares its spread so, else only when its left page would be under a third
## full.
func lay_part(groups: Array[Array], even: bool) -> void:
	starts.append(spreads.size())
	for index: int in groups.size():
		var page: VBoxContainer = _new_page(index == 0)
		for block: Control in groups[index]:
			page.add_child(block)
			var tall: float = page.get_combined_minimum_size().y
			if tall > room(page) and page.get_child_count() > 1:
				page.remove_child(block)
				page = _new_page()
				page.add_child(block)
	var first: Array = spreads[starts.back()]
	var left: Control = first[0]
	if even or left.get_combined_minimum_size().y < room(left) / 3.0:
		_even(first)


## Moves the break between a spread's pages, a block at a time, while that brings their
## heights nearer, the left page never over its room nor ending on a heading.
func _even(spread: Array) -> void:
	if spread.size() < 2:
		spread.append(_page_for(true))
	var left: VBoxContainer = spread[0]
	var right: VBoxContainer = spread[1]
	while true:
		var gap: float = _tall(left) - _tall(right)
		if gap > 0.0 and left.get_child_count() > 1:
			var tail: Control = left.get_child(left.get_child_count() - 1)
			if not _better(left, right, tail, false, absf(gap)):
				break
		elif gap < 0.0 and right.get_child_count() > 1:
			var head: Control = right.get_child(0)
			if not _better(right, left, head, true, absf(gap)):
				break
		else:
			break
	# A heading left at the foot of the left page goes over with what it heads.
	while left.get_child_count() > 1:
		var last: Control = left.get_child(left.get_child_count() - 1)
		if not last.has_meta(HEADING):
			break
		_move(left, right, last, false)


## Moves block from one page to the other, and keeps it there if that brings the pages'
## heights nearer than was and leaves each within its room; else moves it back.
func _better(
	from: VBoxContainer, to: VBoxContainer, block: Control, onto_end: bool, was: float
) -> bool:
	_move(from, to, block, onto_end)
	var now: float = absf(_tall(from) - _tall(to))
	if now < was and _tall(to) <= room(to):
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


## The next page: the right of the spread being laid, or the left of a new one, always a
## new one for a part's first page.
func _new_page(fresh: bool = false) -> VBoxContainer:
	var last: Array = [] if spreads.is_empty() else spreads.back()
	if fresh or spreads.is_empty() or last.size() == 2:
		last = []
		spreads.append(last)
	var page: VBoxContainer = _page_for(last.size() == 1)
	last.append(page)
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
