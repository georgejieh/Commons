class_name DirectiveRow
extends VBoxContainer
## The state store's Directives (ADR 0021), beside its Cadres: each a typed state document
## on a clipboard that hangs on the wall (ADR 0044), with its name, one line per hand type
## it raises giving the Rate now and after, and its price on a tag. The documents fit down
## when they would not stand in the room the page has for them (ADR 0034, rule 5). Issuing
## one is acted out in ink: the document is sealed "Issued", each Rate ticks up to its new
## value, and the document is filed away. Every purchase goes through the run controller.

## Emitted when a Directive has been paid for, so the screen can count the coupons down.
signal spent
## Emitted once an issued document has been filed away, so the screen can refresh.
signal settled

## The width the "Issued" seal is printed at, in pixels.
const SEAL_WIDTH: float = 170.0
## Room the seal keeps from the name and the first Rate line.
const SEAL_CLEARANCE: float = 4.0
## Seconds the seal sits before the Rates tick.
const SEAL_HOLD: float = 0.42
## Seconds the issued document takes to leave.
const LEAVE_TIME: float = 0.32
## How far the document rises as it leaves, in pixels.
const LEAVE_RISE: float = 36.0
## The scale the document shrinks to as it leaves.
const LEAVE_SCALE: float = 0.85
## Seconds between one Rate line starting to tick and the next.
const TICK_STAGGER: float = 0.12

var _controller: RunController
var _desk: ShopDesk
## True while an issue is acted out: no second one, and the screen holds its rerolls.
var _busy: bool = false
## The screen's own purchase in progress, which holds this row too.
var _screen_busy: Callable
var _seal: InkSeal = InkSeal.new()
## The shop's shared slip, which explains each document and its Buy button.
var _slip: DetailSlip = null
## The room the documents fit into, across and down; none until the page has said.
var _room: Vector2 = Vector2.ZERO
## The documents shown.
var _papers: Array[DirectivePaper] = []


func _init() -> void:
	# Each clip stands over its own board, clear of the board above it.
	add_theme_constant_override("separation", roundi(RoomKit.ROOM.clip_rise))


## Takes the shop whose Directives to show and builds the "Issued" seal that stands over the row.
func setup(shop: StallContext) -> void:
	_controller = shop.controller
	_desk = shop.desk
	_screen_busy = shop.busy
	_slip = shop.slip
	_seal.prepare(tr("directive.issued"), ScreenKit.RED, SEAL_WIDTH)
	# Above the documents and out of the row's layout.
	_seal.top_level = true
	_seal.z_index = ScreenKit.LAYER_OVER
	add_child(_seal)


## True while an issue is acted out, so no second one starts.
func is_busy() -> bool:
	return _busy


## The seal pressed on an issued document, for tests and playtests.
func seal() -> InkSeal:
	return _seal


## Keeps the documents in the room column leaves over the shelf, from gap past the Cadres
## in beside to the doorway.
func fit_beside(beside: Control, gap: float, column: RoomColumn) -> void:
	var room: StoreRoom = RoomKit.ROOM
	var fit: Callable = func(tall: float) -> void:
		var wall: float = RoomBackdrop.doorway(column.size).position.x - room.door_gap
		var taken: float = room.side + beside.get_combined_minimum_size().x + gap
		fit_into(Vector2(wall - taken, tall - room.clip_rise))
	column.shelf_room_changed.connect(fit)


## Sets each document down to the board's width by itself, then all of them together to the
## room's height: the Rate lines first, then the price tags, then the names. Nothing is set
## further than it takes, and none of it under its Standard size (ADR 0034, rule 5).
func fit_into(room: Vector2) -> void:
	_room = room
	if room == Vector2.ZERO:
		return
	var rates: Array[Control] = []
	var tags: Array[Control] = []
	var titles: Array[Control] = []
	for paper: DirectivePaper in _papers:
		paper.fit_across(room.x)
		rates.append_array(paper.rates())
		tags.append(paper.buy)
		titles.append(paper.title)
	var stands: Callable = func() -> bool: return get_combined_minimum_size().y <= _room.y
	RoomKit.shrink_words(rates, DirectivePaper.LINE_SIZE, stands)
	RoomKit.shrink_words(tags, DirectivePaper.TAG_SIZE, stands)
	RoomKit.shrink_words(titles, DirectivePaper.NAME_SIZE, stands)


## The documents shown, for tests.
func papers() -> Array[DirectivePaper]:
	return _papers


## The room the documents fit into, for tests.
func room_for_papers() -> Vector2:
	return _room


## Rebuilds the documents from the counter.
func show_offers() -> void:
	_papers.clear()
	for child: Node in get_children():
		if child != _seal:
			remove_child(child)
			child.queue_free()
	var stock: Array[String] = _desk.directive_stock()
	for slot: int in stock.size():
		add_child(_issued() if stock[slot].is_empty() else _document(slot, stock[slot]))
	fit_into(_room)


## A clipboard whose Directive was issued.
func _issued() -> Control:
	var panel: PanelContainer = RoomKit.clipboard()
	panel.custom_minimum_size = Vector2(DirectivePaper.WIDTH, 0)
	var issued: Label = ScreenKit.styled(tr("directive.issued"), CommonsTheme.HEADLINE)
	issued.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	issued.add_theme_color_override("font_color", ScreenKit.RED)
	panel.add_child(issued)
	return panel


func _document(slot: int, directive_id: String) -> Control:
	var paper: DirectivePaper = DirectivePaper.new(_controller, directive_id)
	_papers.append(paper)
	var coupons: int = _controller.run.coupons()
	BuyTicket.dress(paper.buy, _desk.can_buy_directive(slot), _desk.directive_price(slot), coupons)
	var named: String = _controller.texts.directive_name(directive_id)
	var rule: String = _controller.texts.directive_text(directive_id)
	_slip.follow(paper.panel, named, rule)
	_slip.follow(paper.buy, named, rule, paper.panel)
	paper.buy.pressed.connect(_issue.bind(slot, directive_id, paper))
	for trigger: Control in [paper.panel, paper.buy] as Array[Control]:
		RoomAnswer.swings(paper.panel, trigger, RoomAnswer.NAIL, RoomKit.ROOM.swing)
	return paper.panel


## Issues the Directive and acts it out: sealed, each Rate ticked from what it was to what
## it is now, then filed away. Reduced motion skips to the result.
func _issue(slot: int, directive_id: String, paper: DirectivePaper) -> void:
	if _busy or _screen_busy.call():
		return
	var before: Array[int] = DirectiveSheet.rates(_controller, directive_id)
	if _controller.directive(slot) != RunController.OK:
		show_offers()
		return
	Audio.play(AudioEvents.STORE_BUY)
	spent.emit()
	if UiMotion.reduced():
		settled.emit()
		return
	_busy = true
	_place_seal(paper)
	_seal.press()
	var panel: PanelContainer = paper.panel
	RoomAnswer.centre(panel)
	var tween: Tween = panel.create_tween()
	tween.tween_interval(SEAL_HOLD)
	DirectiveSheet.tick(tween, _controller, directive_id, paper.lines, before, TICK_STAGGER)
	tween.tween_interval(UiMotion.PRESETS.count_time)
	tween.tween_callback(_seal.hide)
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(panel, "modulate:a", 0.0, LEAVE_TIME)
	tween.parallel().tween_property(panel, "position:y", panel.position.y - LEAVE_RISE, LEAVE_TIME)
	tween.parallel().tween_property(panel, "scale", Vector2.ONE * LEAVE_SCALE, LEAVE_TIME)
	tween.tween_callback(_filed)


## The seal presses on the spent Buy ticket at the document's top right, sized so it
## covers neither the Directive's name nor its first Rate line.
func _place_seal(paper: DirectivePaper) -> void:
	var middle: Vector2 = paper.buy.global_position + paper.buy.size / 2.0
	var radius: float = SEAL_WIDTH / 2.0
	radius = minf(radius, middle.x - name_right(paper.title) - SEAL_CLEARANCE)
	if not paper.lines.is_empty():
		radius = minf(radius, paper.lines[0].global_position.y - middle.y - SEAL_CLEARANCE)
	_seal.prepare(tr("directive.issued"), ScreenKit.RED, maxf(radius, 1.0) * 2.0)
	_seal.global_position = middle - _seal.size / 2.0


## Where a name's printed text ends on screen, for the seal and for tests.
static func name_right(title: Label) -> float:
	var font: Font = title.get_theme_font("font")
	var font_size: int = title.get_theme_font_size("font_size")
	var wide: float = font.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	return title.global_position.x + wide


func _filed() -> void:
	_busy = false
	settled.emit()
