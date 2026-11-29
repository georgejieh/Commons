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

## The width of a Directive's document, in pixels.
const WIDTH: float = 540.0
## The size of a Directive's name, at Standard text.
const NAME_SIZE: int = 26
## The size of a Rate line, at Standard text.
const LINE_SIZE: int = 18
## The size of the price tag's words, at Standard.
const TAG_SIZE: int = CommonsTheme.STYLE.button_size
## Between a Directive's name and its price tag, whose string reaches toward it.
const TAG_GAP: int = 28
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
## The names, the Rate lines and the price tags shown, which fit down.
var _titles: Array[Control] = []
var _rates: Array[Control] = []
var _tags: Array[Control] = []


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


## Sets the documents down as far as it takes to stand in room, across and down: the Rate
## lines first, then the price tags, then the names, none ever under its Standard size (ADR
## 0034, rule 5).
func fit_into(room: Vector2) -> void:
	_room = room
	if room == Vector2.ZERO:
		return
	_set_type(_titles, TextSize.px(NAME_SIZE))
	_set_type(_tags, TextSize.px(TAG_SIZE))
	TextSize.fit(LINE_SIZE, LINE_SIZE, _fits.bind(_rates))
	TextSize.fit(TAG_SIZE, TAG_SIZE, _fits.bind(_tags))
	TextSize.fit(NAME_SIZE, NAME_SIZE, _fits.bind(_titles))


## True when the documents stand in their room with labels set at px.
func _fits(px: int, words: Array[Control]) -> bool:
	_set_type(words, px)
	var need: Vector2 = get_combined_minimum_size()
	return need.x <= _room.x and need.y <= _room.y


func _set_type(words: Array[Control], px: int) -> void:
	for printed: Control in words:
		printed.add_theme_font_size_override("font_size", px)


## Rebuilds the documents from the counter.
func show_offers() -> void:
	_titles.clear()
	_rates.clear()
	_tags.clear()
	for child: Node in get_children():
		if child != _seal:
			remove_child(child)
			child.queue_free()
	var stock: Array[String] = _desk.directive_stock()
	for slot: int in stock.size():
		add_child(_document(slot, stock[slot]))
	fit_into(_room)


func _document(slot: int, directive_id: String) -> Control:
	var panel: PanelContainer = RoomKit.clipboard()
	panel.custom_minimum_size = Vector2(WIDTH, 0)
	var sheet: VBoxContainer = VBoxContainer.new()
	sheet.add_theme_constant_override("separation", 6)
	panel.add_child(sheet)
	if directive_id.is_empty():
		var issued: Label = ScreenKit.styled(tr("directive.issued"), CommonsTheme.HEADLINE)
		issued.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		issued.add_theme_color_override("font_color", ScreenKit.RED)
		sheet.add_child(issued)
		return panel
	var heading: VBoxContainer = VBoxContainer.new()
	heading.add_theme_constant_override("separation", 0)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(ScreenKit.eyebrow(tr("directive.eyebrow")))
	var title: Label = ScreenKit.label(_controller.texts.directive_name(directive_id), NAME_SIZE)
	title.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	heading.add_child(title)
	var buy: Button = RoomKit.tag_button()
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var coupons: int = _controller.run.coupons()
	BuyTicket.dress(buy, _desk.can_buy_directive(slot), _desk.directive_price(slot), coupons)
	sheet.add_child(ScreenKit.row([heading, buy], TAG_GAP))
	sheet.add_child(HSeparator.new())
	var lines: Array[Label] = []
	for type: int in _controller.items.directive_types(directive_id):
		var line: Label = ScreenKit.label(DirectiveSheet.rate_line(_controller, type), LINE_SIZE)
		line.add_theme_font_override("font", ScreenKit.TYPEWRITER)
		line.autowrap_mode = TextServer.AUTOWRAP_OFF
		sheet.add_child(line)
		lines.append(line)
	_titles.append(title)
	_tags.append(buy)
	_rates.append_array(lines)
	var named: String = _controller.texts.directive_name(directive_id)
	var rule: String = _controller.texts.directive_text(directive_id)
	_slip.follow(panel, named, rule)
	_slip.follow(buy, named, rule, panel)
	buy.pressed.connect(_issue.bind(slot, directive_id, panel, lines, buy, title))
	for trigger: Control in [panel, buy] as Array[Control]:
		RoomAnswer.swings(panel, trigger, RoomAnswer.NAIL, RoomKit.ROOM.swing)
	return panel


## Issues the Directive and acts it out: sealed, each Rate ticked from what it was to what
## it is now, then filed away. Reduced motion skips to the result.
func _issue(
	slot: int, directive_id: String, panel: Control, lines: Array[Label], buy: Control, title: Label
) -> void:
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
	_place_seal(buy, title, lines)
	_seal.press()
	RoomAnswer.centre(panel)
	var tween: Tween = panel.create_tween()
	tween.tween_interval(SEAL_HOLD)
	DirectiveSheet.tick(tween, _controller, directive_id, lines, before, TICK_STAGGER)
	tween.tween_interval(UiMotion.PRESETS.count_time)
	tween.tween_callback(_seal.hide)
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(panel, "modulate:a", 0.0, LEAVE_TIME)
	tween.parallel().tween_property(panel, "position:y", panel.position.y - LEAVE_RISE, LEAVE_TIME)
	tween.parallel().tween_property(panel, "scale", Vector2.ONE * LEAVE_SCALE, LEAVE_TIME)
	tween.tween_callback(_filed)


## The seal presses on the spent Buy ticket at the document's top right, sized so it
## covers neither the Directive's name nor its first Rate line.
func _place_seal(buy: Control, title: Label, lines: Array[Label]) -> void:
	var middle: Vector2 = buy.global_position + buy.size / 2.0
	var radius: float = SEAL_WIDTH / 2.0
	radius = minf(radius, middle.x - name_right(title) - SEAL_CLEARANCE)
	if not lines.is_empty():
		radius = minf(radius, lines[0].global_position.y - middle.y - SEAL_CLEARANCE)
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
