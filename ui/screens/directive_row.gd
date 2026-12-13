class_name DirectiveRow
extends VBoxContainer
## The store's Directive column: one clipboard document per Directive for sale. Buying one
## stamps it "Issued", ticks each Rate up, and removes the document. Purchases go through the
## run controller.

## Emitted when a Directive has been paid for, so the screen can update the coupon count.
signal spent
## Emitted once an issued document has left the column, so the screen can refresh.
signal settled

## Width of the "Issued" seal, in pixels.
const SEAL_WIDTH: float = 170.0
## Minimum gap between the seal and the name or first Rate line, in pixels.
const SEAL_CLEARANCE: float = 4.0
## Seconds the seal is shown before the Rates tick.
const SEAL_HOLD: float = 0.42
## Seconds the issued document takes to fade out.
const LEAVE_TIME: float = 0.32
## Distance the document rises while fading out, in pixels.
const LEAVE_RISE: float = 36.0
## Scale the document shrinks to while fading out.
const LEAVE_SCALE: float = 0.85
## Seconds between the start of one Rate line's tick and the next.
const TICK_STAGGER: float = 0.12

var _controller: RunController
var _desk: ShopDesk
## True while an issue animation plays; blocks a second purchase and the screen's rerolls.
var _busy: bool = false
## Returns true while the screen has a purchase in progress.
var _screen_busy: Callable
var _seal: InkSeal = InkSeal.new()
## The shop's shared detail slip for each document and its Buy button.
var _slip: DetailSlip = null
## Width and height the documents must fit into; zero until the page sets it.
var _room: Vector2 = Vector2.ZERO
## The documents currently shown.
var _papers: Array[DirectivePaper] = []


func _init() -> void:
	# Leaves room for each clip above its board.
	add_theme_constant_override("separation", roundi(RoomKit.ROOM.clip_rise))


## Binds the row to `shop` and creates the "Issued" seal.
func setup(shop: StallContext) -> void:
	_controller = shop.controller
	_desk = shop.desk
	_screen_busy = shop.busy
	_slip = shop.slip
	_seal.prepare(tr("directive.issued"), ScreenKit.RED, SEAL_WIDTH)
	# Draws over the documents and stays out of the row's layout.
	_seal.top_level = true
	_seal.z_index = ScreenKit.LAYER_OVER
	add_child(_seal)


## True while an issue animation plays.
func is_busy() -> bool:
	return _busy


## The "Issued" seal, for tests.
func seal() -> InkSeal:
	return _seal


## Fits the documents into the space `column` leaves between the Cadres in `beside` (plus
## `gap`) and the doorway.
func fit_beside(beside: Control, gap: float, column: RoomColumn) -> void:
	var room: StoreRoom = RoomKit.ROOM
	var fit: Callable = func(shelf_height: float) -> void:
		var wall: float = RoomBackdrop.doorway(column.size).position.x - room.door_gap
		var taken: float = room.side + beside.get_combined_minimum_size().x + gap
		fit_into(Vector2(wall - taken, shelf_height - room.clip_rise))
	column.shelf_room_changed.connect(fit)


## Fits each document to `room.x`, then all of them to `room.y`, shrinking the Rate lines
## first, then the names, then the price tags. Text never goes below its standard size.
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
	var fits_height: Callable = func() -> bool: return get_combined_minimum_size().y <= _room.y
	RoomKit.shrink_words(rates, DirectivePaper.LINE_SIZE, fits_height)
	RoomKit.shrink_words(titles, DirectivePaper.NAME_SIZE, fits_height)
	RoomKit.shrink_words(tags, DirectivePaper.TAG_SIZE, fits_height)


## The documents shown, for tests.
func papers() -> Array[DirectivePaper]:
	return _papers


## The size the documents fit into, for tests.
func room_for_papers() -> Vector2:
	return _room


## Rebuilds the documents from the desk's current stock.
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


## Clipboard for a Directive that has been issued.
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
	var display_name: String = _controller.texts.directive_name(directive_id)
	var rule_text: String = _controller.texts.directive_text(directive_id)
	_slip.follow(paper.panel, display_name, rule_text)
	_slip.follow(paper.buy, display_name, rule_text, paper.panel)
	paper.buy.pressed.connect(_issue.bind(slot, directive_id, paper))
	for trigger: Control in [paper.panel, paper.buy] as Array[Control]:
		RoomAnswer.swings(paper.panel, trigger, RoomAnswer.NAIL, RoomKit.ROOM.swing)
	return paper.panel


## Buys the Directive and plays the animation: seal, Rate ticks, fade out. With reduced
## motion it goes straight to the result.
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


## Places the seal over the Buy button, sized so it covers neither the Directive's name nor
## its first Rate line.
func _place_seal(paper: DirectivePaper) -> void:
	var centre: Vector2 = paper.buy.global_position + paper.buy.size / 2.0
	var radius: float = SEAL_WIDTH / 2.0
	radius = minf(radius, centre.x - name_right(paper.title) - SEAL_CLEARANCE)
	if not paper.lines.is_empty():
		radius = minf(radius, paper.lines[0].global_position.y - centre.y - SEAL_CLEARANCE)
	_seal.prepare(tr("directive.issued"), ScreenKit.RED, maxf(radius, 1.0) * 2.0)
	_seal.global_position = centre - _seal.size / 2.0


## Screen x position where the title's text ends.
static func name_right(title: Label) -> float:
	var font: Font = title.get_theme_font("font")
	var font_size: int = title.get_theme_font_size("font_size")
	var text_width: float = (
		font.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	)
	return title.global_position.x + text_width


func _filed() -> void:
	_busy = false
	settled.emit()
