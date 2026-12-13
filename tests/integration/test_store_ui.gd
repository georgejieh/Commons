extends GdUnitTestSuite
## A Cadre bought in the store stays bought through the next Set, through the UI, and
## after leaving to the title and pressing Continue.

const SEED: int = 4242

var _app: App


func before_test() -> void:
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	_app.new_run(SEED)


func after_test() -> void:
	Saves.run_service().delete()


func _to_store(resume_first: bool) -> void:
	var driver: ControllerScript = ControllerScript.new()
	var turns: int = 0
	while _app.controller.awaiting() != RunController.AWAIT_SET_OVER:
		driver.act(_app.controller)
		turns += 1
		if resume_first and turns == 3:
			assert_bool(_app.continue_run()).is_true()
	_app.controller.finish_set()


func _buy_through_the_screen() -> String:
	var store: StoreScreen = _app.show_screen(ScreenId.STORE, true)
	await await_idle_frame()
	var bought: String = ""
	for slot: int in _app.controller.store.store_stock().size():
		if _app.controller.store.can_buy(slot):
			bought = _app.controller.store.store_stock()[slot]
			for button: Button in store.find_children("*", "Button", true, false):
				if button.theme_type_variation == CommonsTheme.COUPON and not button.disabled:
					button.pressed.emit()
					break
			break
	return bought


func test_a_bought_cadre_lasts_into_the_next_set() -> void:
	_to_store(false)
	var bought: String = await _buy_through_the_screen()
	assert_str(bought).is_not_empty()
	var held_cadres: Array[String] = _app.controller.state_copy().inventory.cadres
	assert_array(held_cadres).contains([bought])
	_app.controller.leave_store()
	assert_array(_app.controller.state_copy().inventory.cadres).contains([bought])


func test_a_bought_cadre_survives_a_resume_before_the_store() -> void:
	_to_store(true)
	var bought: String = await _buy_through_the_screen()
	if bought.is_empty():
		return
	_app.controller.leave_store()
	assert_array(_app.controller.state_copy().inventory.cadres).contains([bought])
	assert_bool(_app.continue_run()).is_true()
	assert_array(_app.controller.state_copy().inventory.cadres).contains([bought])


## Buying a Cadre and issuing a Directive with the keyboard leave focus on the page when the
## counter is rebuilt, so the keyboard and pad can continue.
func test_the_focus_stays_on_the_page_after_a_keyboard_purchase() -> void:
	_to_store(false)
	_app.controller.run_loop().state.coupons = 60
	_app.controller.reseal_book()
	var store: StoreScreen = _app.show_screen(ScreenId.STORE, true)
	await await_idle_frame()
	var tag: Button = store.cadres.row.get_child(0).find_children("*", "Button", true, false)[0]
	for directive: bool in [false, true]:
		if directive:
			tag = store.directives.papers()[0].buy
		var context: String = tag.text
		var coupons: int = _app.controller.run.coupons()
		tag.grab_focus()
		await TestInput.tap_key(self, KEY_SPACE)
		var settled: Callable = func() -> bool: return not store.is_issuing()
		await TestWait.until(self, settled, "the purchase to play out")
		assert_int(_app.controller.run.coupons()).override_failure_message(context).is_less(coupons)
		(
			assert_object(get_viewport().gui_get_focus_owner())
			. override_failure_message(context)
			. is_not_null()
		)
