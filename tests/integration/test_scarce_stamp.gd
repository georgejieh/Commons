extends GdUnitTestSuite
## A Cadre that seldom reaches a counter is stamped Scarce, so a rare one cannot
## be taken for a routine one: the stamp is on the rare card and no other, it is pressed
## a beat after the cards arrive, and with motion off it is simply there. Its ink stays
## inside the picture, clear of the gilt frame. The tooltip says what the word means.

const SEED: int = 4242
const POOL: CadrePool = preload("res://data/run/cadre_pool.tres")
const MARKET_POOL: CadrePool = preload("res://data/run/market_pool.tres")
const PARAMS: ShopParams = preload("res://data/run/default_shop.tres")
const MARKET_PARAMS: ShopParams = preload("res://data/run/black_market.tres")
const RARE: String = "seed_grain"
const COMMON: String = "canteen"

var _app: App


func before_test() -> void:
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	_app.new_run(SEED)
	var driver: ControllerScript = ControllerScript.new()
	driver.play_to(self, _app.controller, RunController.AWAIT_SET_OVER)
	_app.controller.finish_set()


func after_test() -> void:
	Settings.set_value("reduced_motion", false)
	Saves.run_service().delete()


## Opens the state store with a rare Cadre and a common one on its counter, behind the
## controller, as only tests do.
func _store() -> StoreScreen:
	var loop: RunLoop = _app.controller.run_loop()
	var pool: Array[ModifierDef] = POOL.cadres.duplicate()
	var stock: Array[String] = [RARE, COMMON]
	# A store of the whole pool, built as the run builds one, so both Cadres are open.
	loop.visit.shop = RunShop.new(loop.state, loop.pools.store, pool)
	loop.visit.shop.stock_with(stock, [])
	var store: StoreScreen = _app.show_screen(ScreenId.STORE, true)
	await await_idle_frame()
	return store


func _stamps(under: Node) -> Array[ScarceStamp]:
	var found: Array[ScarceStamp] = []
	for node: Node in under.find_children("*", "Control", true, false):
		if node is ScarceStamp:
			found.append(node as ScarceStamp)
	return found


func _buy_button(card: Node) -> Button:
	for button: Button in card.find_children("*", "Button", true, false):
		if button.theme_type_variation == CommonsTheme.COUPON:
			return button
	return null


func test_only_the_top_rarity_is_rare() -> void:
	var shop: RunShop = RunShop.new(RunState.new(1), PARAMS, POOL.cadres)
	shop.open()
	var stock: Array[String] = [RARE, COMMON, RunShop.SOLD]
	shop.stock_with(stock, shop.directive_stock())
	assert_bool(shop.is_rare(0)).is_true()
	assert_bool(shop.is_rare(1)).is_false()
	assert_bool(shop.is_rare(2)).is_false()
	assert_bool(shop.is_rare(9)).is_false()
	# The rare tier is the last weight on both counters, and no Cadre is rarer.
	assert_int(PARAMS.rarity_weights.size()).is_equal(ModifierDef.Rarity.size())
	assert_int(MARKET_PARAMS.rarity_weights.size()).is_equal(ModifierDef.Rarity.size())
	for definition: ModifierDef in POOL.cadres + MARKET_POOL.cadres:
		assert_int(definition.rarity).is_between(0, ModifierDef.Rarity.RARE)


func test_a_scarce_cadre_is_stamped_and_a_routine_one_is_not() -> void:
	var store: StoreScreen = await _store()
	var cards: Array[Node] = store.blocks()["counter"].get_children()
	var marked: Array[ScarceStamp] = _stamps(cards[0])
	assert_int(marked.size()).is_equal(1)
	assert_int(_stamps(cards[1]).size()).is_equal(0)
	var stamp: ScarceStamp = marked[0]
	assert_str(stamp.word()).is_equal(tr("store.scarce").to_upper())
	# The cards are still arriving: the stamp has not landed.
	assert_float(stamp.modulate.a).is_equal(0.0)
	var landed: Callable = func() -> bool:
		return stamp.modulate.a == 1.0 and stamp.scale == Vector2.ONE and stamp.rotation == 0.0
	await TestWait.until(self, landed, "the stamp to land")
	assert_float(stamp.modulate.a).is_equal(1.0)
	assert_vector(stamp.scale).is_equal(Vector2.ONE)
	assert_float(stamp.rotation).is_equal(0.0)
	# At rest it lies on the card, over the picture and clear of the name under it.
	var card: Rect2 = (cards[0] as Control).get_global_rect()
	var picture: Rect2 = (stamp.get_parent() as Control).get_global_rect()
	var shown: Rect2 = stamp.get_global_rect()
	assert_bool(card.encloses(shown)).is_true()
	assert_float(shown.end.y).is_less_equal(picture.end.y)
	# The word is explained where the rules are, and only on the scarce card.
	var note: String = tr("store.scarce.note")
	_buy_button(cards[0]).grab_focus()
	assert_str(store.slip.shown_rule()).contains(note)
	_buy_button(cards[1]).grab_focus()
	assert_str(store.slip.shown_rule()).not_contains(note)
	_buy_button(cards[1]).release_focus()
	# A page refreshed, as after a purchase, shows it at rest: it is pressed once.
	store.refresh()
	await await_idle_frame()
	var now: Array[ScarceStamp] = _stamps(store.blocks()["counter"].get_child(0))
	assert_int(now.size()).is_equal(1)
	assert_float(now[0].modulate.a).is_equal(1.0)


func test_with_motion_off_the_stamp_is_simply_there() -> void:
	Settings.set_value("reduced_motion", true)
	var store: StoreScreen = await _store()
	var marked: Array[ScarceStamp] = _stamps(store.blocks()["counter"].get_child(0))
	assert_int(marked.size()).is_equal(1)
	assert_float(marked[0].modulate.a).is_equal(1.0)
	assert_vector(marked[0].scale).is_equal(Vector2.ONE)


## The stamp's ink stays inside the picture, CLEAR inside its top and right edges and so
## clear of the gilt frame round it, at every text size on both windows.
func test_the_stamp_stays_inside_the_picture() -> void:
	Settings.set_value("reduced_motion", true)
	var was: Vector2i = get_tree().root.size
	for level: int in TextSize.count():
		Settings.set_value(TextSize.SETTING, level)
		for screen: Vector2i in ClipCheck.SIZES:
			get_tree().root.size = screen
			var store: StoreScreen = await _store()
			var stamp: ScarceStamp = _stamps(store.blocks()["counter"].get_child(0))[0]
			var picture: Control = stamp.get_parent()
			var laid: Callable = func() -> bool: return picture.size.x > 0.0
			await TestWait.until(self, laid, "the picture laid out")
			var inside: Rect2 = picture.get_global_rect().grow(-ScarceStamp.CLEAR)
			var ink: Rect2 = stamp.ink_rect()
			ink.position += stamp.global_position
			(
				assert_bool(inside.grow(0.5).encloses(ink))
				. override_failure_message("text %d %s: %s in %s" % [level, screen, ink, inside])
				. is_true()
			)
	Settings.set_value(TextSize.SETTING, 0)
	get_tree().root.size = was
