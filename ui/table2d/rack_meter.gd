class_name RackMeter
extends RefCounted
## One of the rack's two meters: its prop (grain sack for Famine, suggestion box for
## Denunciation; a DeskToy that reacts to touch), its gauge (a brass holder with the name and
## a MeterStrip, or "None reported" while the figures are hidden), and a MeterTicket showing
## how much it changed. The bar extends DeskTop.meter_rise upward under the name's capitals.

## Font size of "None reported" where the bar would be.
const NONE_SIZE: int = 18

## The meter's bar.
var bar: MeterStrip
## The brass holder containing the bar.
var holder: PanelContainer
## The prop beside the gauge; it reacts to touch.
var toy: DeskToy
## Ticket showing how much the meter changed.
var ticket: MeterTicket
var _none: Label = Label.new()


## Adds the prop `prop_name` and the gauge for `meter` to `row`, using `strip` as its bar,
## and adds the change ticket to `ticket_layer`.
func _init(
	meter: String, strip: MeterStrip, prop_name: String, row: Control, ticket_layer: Control
) -> void:
	var desk: DeskTop = TableDesk.DESK
	bar = strip
	var prop: TextureRect = RoomKit.thing(prop_name, desk.meter_thing)
	row.add_child(prop)
	var is_sack: bool = meter == RunCorrections.FAMINE
	toy = DeskToy.make(prop, ThingMotion.Kind.SQUEEZE if is_sack else ThingMotion.Kind.RATTLE)
	toy.strength = DeskToy.meter_strength.bind(bar, is_sack)
	holder = RackGauge.plate(TranslationServer.translate("meter." + meter), bar)
	bar.custom_minimum_size = RackGauge.bar_size(holder, desk.meter_bar)
	bar.custom_minimum_size.y += desk.meter_rise
	var lines: VBoxContainer = holder.get_child(0) as VBoxContainer
	lines.add_theme_constant_override("separation", -desk.meter_rise)
	# Same width as the bar, so the gauge keeps its size when the text replaces the bar.
	_none.text = ShownFigures.none_reported()
	_none.custom_minimum_size = Vector2(bar.custom_minimum_size.x, 0)
	_none.add_theme_color_override("font_color", ScreenKit.INK)
	_none.add_theme_font_size_override("font_size", TextSize.px(NONE_SIZE))
	_none.visible = false
	lines.add_child(_none)
	row.add_child(holder)
	ticket = MeterTicket.new(1 if is_sack else 2)
	ticket_layer.add_child(ticket)


## Shows the bar, or "None reported" in its place when `show_bar` is false.
func show_as(show_bar: bool) -> void:
	bar.visible = show_bar
	_none.visible = not show_bar
	if not show_bar:
		_fit_none()


## Shows `change` on the ticket, below the holder at the x where the fill will end once the
## bar reaches `goal`.
func say(change: int, goal: float) -> void:
	var fill: Rect2 = bar.get_global_transform() * bar.fill_rect_at(goal)
	ticket.say(change, fill.end.x, ArtSilhouette.on_screen(holder))


## Shrinks the "None reported" text, never below the standard size, to fit the bar's width,
## so the rack keeps its size at every text size.
func _fit_none() -> void:
	var font: Font = _none.get_theme_font("font")
	var fits: Callable = func(font_size: int) -> bool:
		var line: Vector2 = font.get_string_size(
			_none.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
		)
		return line.x <= _none.custom_minimum_size.x
	_none.add_theme_font_size_override("font_size", TextSize.fit(NONE_SIZE, NONE_SIZE, fits))
