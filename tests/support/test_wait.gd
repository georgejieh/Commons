class_name TestWait
extends RefCounted
## Waits frame by frame for a condition and fails the test with a description if it is not
## met in time.

## Longest a wait takes, in seconds of play. Generous because headless runs can be slow.
const SECONDS: float = 10.0


## Waits until `done` returns true and returns whether it did; fails the test on timeout.
static func until(
	suite: GdUnitTestSuite, done: Callable, description: String, seconds: float = SECONDS
) -> bool:
	var tree: SceneTree = suite.get_tree()
	var waited: float = 0.0
	while not bool(done.call()):
		if waited >= seconds:
			suite.fail("Waited %.1f s for %s" % [seconds, description])
			return false
		await tree.process_frame
		waited += suite.get_process_delta_time()
	return true


## Like `until()`, but presses the confirm key to dismiss each round's result once it can be
## dismissed, since the result holds back later events until then.
static func at_table(
	suite: GdUnitTestSuite,
	table: TableScreen,
	done: Callable,
	description: String,
	seconds: float = SECONDS
) -> bool:
	var tree: SceneTree = suite.get_tree()
	var waited: float = 0.0
	while not bool(done.call()):
		if waited >= seconds:
			suite.fail("Waited %.1f s for %s" % [seconds, description])
			return false
		if table.moments.result.can_let_go():
			await TestInput.tap_key(suite, KEY_ENTER)
		await tree.process_frame
		waited += suite.get_process_delta_time()
	return true


## Waits until `read_value` returns the same value two frames running, as a finished motion
## does, and returns whether it did; fails on timeout. A motion that has not started also
## looks still, so start it first.
static func still(
	suite: GdUnitTestSuite, read_value: Callable, description: String, seconds: float = SECONDS
) -> bool:
	var last: Array = [null]
	var held: Callable = func() -> bool:
		var current: Variant = read_value.call()
		var same: bool = current == last[0]
		last[0] = current
		return same
	return await until(suite, held, description, seconds)
