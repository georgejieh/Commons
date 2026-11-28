extends GdUnitTestSuite
## A tool can play a run again: with the app's fixed seed set, run setup begins the full
## run and the demo with that seed; with none set, a run takes the clock's.

const SEED: int = 90210
## Seconds the clock may move while the page is built.
const SLACK: int = 5

var _app: App


func before_test() -> void:
	AppKit.fresh_saves(self)
	_app = AppKit.make(self)
	await await_idle_frame()


func after_test() -> void:
	Saves.run_service().delete()
	Saves.profile_service().delete()


func test_run_setup_takes_the_fixed_seed() -> void:
	_app.fixed_seed = SEED
	var setup: RunSetupScreen = _app.show_screen(ScreenId.RUN_SETUP)
	assert_int(setup.run_seed()).is_equal(SEED)
	_app.demo = true
	var page: RunSetupScreen = _app.show_screen(ScreenId.RUN_SETUP)
	TestInput.press(self, page, tr("setup.start"))
	await await_idle_frame()
	assert_bool(_app.controller.has_run()).is_true()
	assert_int(_app.controller.run.run_seed()).is_equal(SEED)


func test_without_one_the_seed_is_the_clocks() -> void:
	var now: int = int(Time.get_unix_time_from_system())
	var setup: RunSetupScreen = _app.show_screen(ScreenId.RUN_SETUP)
	assert_int(setup.run_seed()).is_between(now, now + SLACK)
