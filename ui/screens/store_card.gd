class_name StoreCard
extends RefCounted
## One Cadre on a shop's back shelf: a gilt frame (ADR 0044) round the Cadre's art, or the
## printed empty frame it will sit in while it has none, then its name and its full rules
## with every value filled in, then its price tag, hung across the foot; or a sold place,
## the frame with one word in it. Each keyword in the rules explains itself on hover, and
## the screen's DetailSlip shows the rules again while the tag is hovered or has focus, so
## keyboard and gamepad read them too. A Cadre that seldom reaches the counter is stamped
## Scarce on its picture (ScarceStamp), and its slip says so.

## The art's height on the card, in pixels.
const ART_HEIGHT: float = 158.0
## The card's padding, both sides together, which the picture is narrower by.
const FACE_INSET: float = 48.0
## The font size of the Cadre's name on the card, readable on a 1080 screen.
const NAME_SIZE: int = 27
## The font size of the Cadre's rules on the card, readable on a 1080 screen.
const RULE_SIZE: int = 17
## How far down a sold place's frame its bare nail is, in pixels.
const NAIL_DOWN: float = 48.0
## The node name of the rules under the Cadre's name.
const RULES: String = "Rules"


## The card for slot; buy is called with the card's panel when its button is pressed.
static func make(
	controller: RunController,
	desk: ShopDesk,
	slot: int,
	cadre_id: String,
	slip: DetailSlip,
	buy: Callable,
	ink: Color = ScreenKit.RED
) -> Control:
	var frame: RoomBox = RoomBox.new(
		RoomParts.FRAME, RoomShadow.Kind.STANDS, RoomKit.even(RoomKit.ROOM.frame_inset)
	)
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", frame)
	panel.custom_minimum_size = StoreScreen.CARD
	panel.size_flags_vertical = Control.SIZE_SHRINK_END
	var card: VBoxContainer = VBoxContainer.new()
	card.add_theme_constant_override("separation", 6)
	panel.add_child(card)
	if cadre_id.is_empty():
		var sold: Label = ScreenKit.styled(
			TranslationServer.translate("store.sold"), CommonsTheme.HEADLINE
		)
		sold.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sold.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sold.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		card.add_child(sold)
		var nail: Control = Control.new()
		nail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nail.draw.connect(_draw_nail.bind(nail))
		panel.add_child(nail)
		UiMotion.stamp(sold)
		return panel
	var title: String = TranslationServer.translate("modifier.%s.name" % cadre_id)
	var rule: String = ScreenKit.rule_text(controller, cadre_id)
	var picture: Control = face(cadre_id, StoreScreen.CARD.x)
	card.add_child(picture)
	var printed: Control = words(title, rule)
	card.add_child(printed)
	# What the slip says: the rules, and under them that it is scarce when it is.
	var told: String = rule
	if desk.is_scarce(slot):
		var stamp: ScarceStamp = ScarceStamp.new(TranslationServer.translate("store.scarce"), ink)
		stamp.place_on(StoreScreen.CARD.x - FACE_INSET)
		picture.add_child(stamp)
		told += "\n\n" + TranslationServer.translate("store.scarce.note")
	var button: Button = RoomKit.tag_button()
	var coupons: int = controller.run.coupons()
	var why: BuyTicket.Why = BuyTicket.Why.FULL
	if desk.sold_back.has(desk.stock()[slot]):
		why = BuyTicket.Why.SOLD_BACK
	BuyTicket.dress(button, desk.can_buy(slot), desk.price(slot), coupons, why)
	slip.follow(button, title, told, panel)
	card.add_child(button)
	button.pressed.connect(buy.bind(panel))
	RoomAnswer.tips(panel, frame, button)
	RoomAnswer.swings_tag(button, panel)
	var rules: KeywordText = printed.get_node(RULES)
	panel.resized.connect(_fit_rules.bind(panel, rules))
	return panel


## The nail a print hung from, left bare in a sold place.
static func _draw_nail(nail: Control) -> void:
	var at: Vector2 = Vector2(nail.size.x / 2.0, NAIL_DOWN)
	RoomKit.pin(nail.get_canvas_item(), at, RoomKit.ROOM.nail_width)


## The Cadre's art across the card's top, or the empty frame it will fill.
static func face(cadre_id: String, wide: float) -> Control:
	var extent: Vector2 = Vector2(wide - FACE_INSET, ART_HEIGHT)
	if not ScreenKit.ART.has_cadre(cadre_id):
		return ArtFrame.new(extent)
	var picture: TextureRect = TextureRect.new()
	picture.texture = ScreenKit.cadre_art(cadre_id)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.custom_minimum_size = extent
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture


## The name in dark type, then the rules with their keywords marked.
static func words(title: String, rule: String) -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var name: Label = ScreenKit.label(title, NAME_SIZE)
	name.add_theme_font_override("font", ScreenKit.DISPLAY_BOLD)
	var wide: float = StoreScreen.CARD.x - FACE_INSET
	NameFit.apply(name, title, wide, TextSize.px(NAME_SIZE), TextSize.least(NameFit.LEAST))
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(name)
	var rules: KeywordText = KeywordText.new()
	rules.name = RULES
	var px: int = TextSize.px(RULE_SIZE)
	rules.add_theme_font_size_override("normal_font_size", px)
	rules.add_theme_color_override("default_color", ScreenKit.INK)
	rules.set_rule(rule)
	column.add_child(rules)
	return column


## A card's rules are print in a box of the card's fixed height (ADR 0034, rule 5): when
## at a larger text size they would stand the card taller than CARD, they are set smaller,
## as far as it takes and never under their Standard size.
static func _fit_rules(panel: Control, rules: KeywordText) -> void:
	var tall: float = panel.get_combined_minimum_size().y
	if tall <= StoreScreen.CARD.y:
		return
	var room: float = StoreScreen.CARD.y - (tall - rules.get_content_height())
	var fits: Callable = func(px: int) -> bool:
		rules.add_theme_font_size_override("normal_font_size", px)
		return rules.get_content_height() <= room
	fits.call(TextSize.fit(RULE_SIZE, RULE_SIZE, fits))
