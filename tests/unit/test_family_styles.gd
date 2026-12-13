extends GdUnitTestSuite
## Every family and youth loads with its style of play: the hand types it likes and how much,
## and the room it leaves its side, as its config takes them from the personality table.

const BOMBS: Array[int] = [Pattern.Type.BOMB, Pattern.Type.ROCKET]
const PAIRS: Array[int] = [Pattern.Type.PAIR]
const TRIOS: Array[int] = [Pattern.Type.TRIO, Pattern.Type.TRIO_SINGLE, Pattern.Type.TRIO_PAIR]
const CHAINS: Array[int] = [
	Pattern.Type.STRAIGHT,
	Pattern.Type.PAIR_CHAIN,
	Pattern.Type.AIRPLANE,
	Pattern.Type.AIRPLANE_SINGLES,
	Pattern.Type.AIRPLANE_PAIRS,
]
const LOW: int = Personality.Level.LOW
const MID: int = Personality.Level.MID
const HIGH: int = Personality.Level.HIGH
const NONE: Array[int] = []
## Each villager's liked types and liking level; a villager with none likes nothing.
const STYLES: Dictionary[String, Array] = {
	"families/chen": [BOMBS, HIGH],
	"families/deng": [NONE, LOW],
	"families/feng": [CHAINS, LOW],
	"families/gao": [PAIRS, MID],
	"families/li": [TRIOS, HIGH],
	"families/liu": [PAIRS, HIGH],
	"families/ma": [NONE, LOW],
	"families/qin": [CHAINS, MID],
	"families/sun": [CHAINS, HIGH],
	"families/tang": [CHAINS, MID],
	"families/wang": [PAIRS, LOW],
	"families/xu": [TRIOS, LOW],
	"families/zhao": [BOMBS, MID],
	"families/zhou": [TRIOS, MID],
	"youth/youth_a": [PAIRS, LOW],
	"youth/youth_b": [TRIOS, LOW],
}


func _personality(path: String) -> Personality:
	var family: FamilyDef = load("res://data/villagers/%s.tres" % path) as FamilyDef
	assert_object(family).override_failure_message(path).is_not_null()
	return family.personality


func test_every_villager_loads_with_its_style() -> void:
	var table: PersonalityTable = BotConfig.TABLE
	for path: String in STYLES:
		var personality: Personality = _personality(path)
		var liked: Array[int] = []
		liked.assign(STYLES[path][0])
		var config: BotConfig = BotConfig.from_personality(personality)
		var message: String = "%s likes %s" % [path, str(personality.liked)]
		assert_array(Array(personality.liked)).override_failure_message(message).is_equal(liked)
		if liked.is_empty():
			assert_bool(config.liking.is_empty()).override_failure_message(path).is_true()
		else:
			for type: int in Pattern.Type.size():
				var expected: float = table.liking[STYLES[path][1]] if liked.has(type) else 0.0
				(
					assert_float(config.liking_for(type as Pattern.Type))
					. override_failure_message("%s, type %d" % [path, type])
					. is_equal_approx(expected, 1e-6)
				)
		var room: float = table.room[personality.cooperation]
		assert_float(config.room).override_failure_message(path).is_equal_approx(room, 1e-6)


func test_every_family_in_the_village_is_covered() -> void:
	for family: FamilyDef in RunDefaults.VILLAGE.families:
		(
			assert_bool(STYLES.has("families/" + family.id))
			. override_failure_message(family.id)
			. is_true()
		)
