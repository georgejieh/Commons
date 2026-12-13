extends GdUnitTestSuite
## The name data: each era pool holds 40 capitalised pinyin names with none repeated or
## blocked, the offered surnames belong to no village family, and generations map to pools.

const BOOK: NameBook = preload("res://data/villagers/names.tres")
const POOL_SIZE: int = 40
const OFFERED: int = 24


func test_every_pool_is_forty_capitalised_pinyin_names_none_blocked_or_twice() -> void:
	var pinyin: RegEx = RegEx.create_from_string("^[A-Z][a-z]+$")
	for pool: NamePool in BOOK.pools:
		assert_int(pool.names.size()).override_failure_message(pool.id).is_equal(POOL_SIZE)
		var seen: Dictionary[String, bool] = {}
		for given: String in pool.names:
			assert_object(pinyin.search(given)).override_failure_message(given).is_not_null()
			assert_bool(BOOK.blocked_given.has(given)).override_failure_message(given).is_false()
			assert_bool(seen.has(given)).override_failure_message(given).is_false()
			seen[given] = true


func test_the_offered_surnames_and_the_fallback_belong_to_no_village_family() -> void:
	assert_int(BOOK.offered_surnames.size()).is_equal(OFFERED)
	var village: Array[String] = []
	for family: FamilyDef in RunDefaults.VILLAGE.families:
		village.append(tr(family.name_key))
	for surname: String in BOOK.offered_surnames + [BOOK.fallback_surname]:
		assert_bool(village.has(surname)).override_failure_message(surname).is_false()
	# The fallback is no youth's either, so a run with no profile moves no youth's surname.
	for key: String in RunDefaults.VILLAGE.youth_surnames:
		assert_str(tr(key)).is_not_equal(BOOK.fallback_surname)


func test_generations_take_their_pools() -> void:
	var expected: Dictionary[int, int] = {0: 0, 1: 0, 2: 1, 3: 2, 4: 3, 5: 3, 9: 3}
	for generation: int in expected:
		assert_int(BOOK.pool_index(generation)).is_equal(expected[generation])


func test_a_blocked_name_is_blocked_with_its_surname_alone() -> void:
	assert_bool(BOOK.blocked("Zhang", "Zedong")).is_true()
	assert_bool(BOOK.blocked("Wang", "Ming")).is_true()
	assert_bool(BOOK.blocked("Zhang", "Ming")).is_false()
	assert_bool(BOOK.blocked("Li", "Jianguo")).is_true()
	assert_bool(BOOK.blocked("Wang", "Jianguo")).is_false()
