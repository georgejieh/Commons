class_name RackMeter
extends RefCounted
## One of the rack's two meters (ADR 0046): the thing that stands for it, the grain sack by
## Famine and the suggestion box by Denunciation, which answers a touch (DeskToy); its
## gauge, a paper strip in a brass holder with the meter's name and its bar (MeterStrip),
## or "None reported" in the bar's place while the file hides it (ADR 0022); and the
## ticket that says by how much it moved at the table (MeterTicket). The bar reaches
## DeskTop.meter_rise up into the room under its name's capitals, so it stands taller with
## the holder, the name and the rack's line where they were (fix 22).

## The size of "None reported" where a meter's bar would be.
const NONE_SIZE: int = 18

## The meter's bar.
var bar: MeterStrip
## The brass holder the bar's strip stands in.
var holder: PanelContainer
## The thing beside the gauge, answering a touch.
var toy: DeskToy
## The ticket that says how far the meter moved.
var ticket: MeterTicket
var _none: Label = Label.new()


## Lays the meter's thing and its gauge in row, and its ticket over, for meter with made as
## its bar and thing the part standing for it.
func _init(meter: String, made: MeterStrip, thing: String, row: Control, over: Control) -> void:
	var desk: DeskTop = TableDesk.DESK
	bar = made
	var standing: TextureRect = RoomKit.thing(thing, desk.meter_thing)
	row.add_child(standing)
	var sack: bool = meter == RunCorrections.FAMINE
	toy = DeskToy.make(standing, ThingMotion.Kind.SQUEEZE if sack else ThingMotion.Kind.RATTLE)
	toy.strength = DeskToy.meter_strength.bind(bar, sack)
	holder = RackGauge.plate(TranslationServer.translate("meter." + meter), bar)
	bar.custom_minimum_size = RackGauge.bar_size(holder, desk.meter_bar)
	bar.custom_minimum_size.y += desk.meter_rise
	var lines: VBoxContainer = holder.get_child(0) as VBoxContainer
	lines.add_theme_constant_override("separation", -desk.meter_rise)
	# The same width as the bar, so the strip keeps its size when the words replace it.
	_none.text = ShownFigures.none_reported()
	_none.custom_minimum_size = Vector2(bar.custom_minimum_size.x, 0)
	_none.add_theme_color_override("font_color", ScreenKit.INK)
	_none.add_theme_font_size_override("font_size", TextSize.px(NONE_SIZE))
	_none.visible = false
	lines.add_child(_none)
	row.add_child(holder)
	ticket = MeterTicket.new(1 if sack else 2)
	over.add_child(ticket)


## Shows the bar as it is, or with shown false "None reported" in its place.
func show_as(shown: bool) -> void:
	bar.visible = shown
	_none.visible = not shown
	if not shown:
		_fit_none()


## Says change on the ticket, hung from the holder's foot under where the fill will end
## once the bar stands at goal.
func say(change: int, goal: float) -> void:
	var fill: Rect2 = bar.get_global_transform() * bar.fill_rect_at(goal)
	ticket.say(change, fill.end.x, ArtSilhouette.on_screen(holder))


## Fits the words shown where the bar would be down, never under Standard, to the bar's
## width, so the rack keeps its room at every text size (ADR 0034).
func _fit_none() -> void:
	var font: Font = _none.get_theme_font("font")
	var fits: Callable = func(font_size: int) -> bool:
		var line: Vector2 = font.get_string_size(
			_none.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
		)
		return line.x <= _none.custom_minimum_size.x
	_none.add_theme_font_size_override("font_size", TextSize.fit(NONE_SIZE, NONE_SIZE, fits))
