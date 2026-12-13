class_name AudioEvents
extends RefCounted
## Maps each run and round event to the name of its sound effect, which views play through
## the Audio autoload.

## The sound name for each RunEvent type; "" for one that brings no sound of its own.
const RUN_NAMES: Dictionary[RunEvent.Type, String] = {
	RunEvent.Type.SET_STARTED: "set_started",
	RunEvent.Type.DEBUFF_ADDED: "debuff_added",
	RunEvent.Type.DEALT: "dealt",
	RunEvent.Type.REDEALT: "redealt",
	RunEvent.Type.BID: "bid",
	RunEvent.Type.LANDLORD_CHOSEN: "landlord_chosen",
	RunEvent.Type.SWAPPED: "swapped",
	RunEvent.Type.ROUND: "",
	RunEvent.Type.PLAY_SCORED: "play_scored",
	RunEvent.Type.ROUND_SCORED: "round_scored",
	RunEvent.Type.BANKED: "banked",
	RunEvent.Type.NEED_DECLARED: "need_declared",
	RunEvent.Type.SHARE_PAID: "share_paid",
	RunEvent.Type.SEAT_KEPT: "seat_kept",
	RunEvent.Type.SEAT_LOST: "seat_lost",
	RunEvent.Type.METER_CHANGED: "meter_changed",
	RunEvent.Type.SET_ENDED: "set_ended",
	RunEvent.Type.SETBACK: "setback",
	RunEvent.Type.RUN_DIED: "run_died",
	RunEvent.Type.REEDUCATED: "reeducated",
	RunEvent.Type.RESENTMENT: "resentment",
	RunEvent.Type.AUDITED: "audited",
	RunEvent.Type.VILLAGER_DENOUNCED: "villager_denounced",
	RunEvent.Type.ROSTER_CHANGED: "roster_changed",
	RunEvent.Type.BOSS_CHOSEN: "boss_chosen",
	RunEvent.Type.CADRE_PURGED: "cadre_purged",
	RunEvent.Type.AUDIT_ROLLED: "audit_rolled",
	RunEvent.Type.OVERFULFILLED: "overfulfilled",
	RunEvent.Type.CAMPAIGN_USED: "campaign_used",
	RunEvent.Type.CARDS_MARKED: "cards_marked",
	RunEvent.Type.CARDS_MOVED: "cards_moved",
	RunEvent.Type.PASS_FORCED: "pass_forced",
	RunEvent.Type.LETTER_LAPSED: "letter_lapsed",
	RunEvent.Type.STAKE_SETTLED: "stake_settled",
	RunEvent.Type.DEBUFF_LIFTED: "debuff_lifted",
	RunEvent.Type.COUPONS_GAINED: "coupons_gained",
	RunEvent.Type.CADRE_FIRED: "cadre_fired",
	RunEvent.Type.CARDS_PASSED: "cards_passed",
	RunEvent.Type.CADRE_CONFISCATED: "cadre_confiscated",
	RunEvent.Type.PLOT_SEIZED: "plot_seized",
	RunEvent.Type.GRAIN_TAXED: "grain_taxed",
	RunEvent.Type.BANK_VOIDED: "bank_voided",
	RunEvent.Type.STARVED: "family_starved",
	RunEvent.Type.DEPOSED: "family_deposed",
	# The Famine it adds is announced by a meter-change sound.
	RunEvent.Type.STOOD_BY: "",
	# The call-out naming a wild rank uses the store's stamp sound.
	RunEvent.Type.WILD_RANKS: "store_buy",
	# The books-corrected notice plays its own sound.
	RunEvent.Type.BOOKS_CORRECTED: "",
	# The screen plays the shop's stamp sound for a sale back to a shop.
	RunEvent.Type.CADRE_SOLD: "",
	RunEvent.Type.CAMPAIGN_SOLD: "",
	# The screen plays the shop's stamp sound when the desk marks a card.
	RunEvent.Type.DECK_CARD_MARKED: "",
	# The deal's own sound covers what the deal shows before the bid.
	RunEvent.Type.CARDS_SET_ASIDE: "",
	RunEvent.Type.KITTY_SEEN: "",
	# The round-close callout plays its own sound.
	RunEvent.Type.STAKES_PAID: "",
	# The audit's seal sounds cover a forfeited pool.
	RunEvent.Type.COMMONS_FORFEITED: "",
	# The split's sound covers the hunger stamp on a household's card.
	RunEvent.Type.VILLAGER_HUNGER: "",
}
## The sound name for each RoundEvent type, used when a ROUND event wraps one.
const ROUND_NAMES: Dictionary[RoundEvent.Type, String] = {
	RoundEvent.Type.ROUND_STARTED: "round_started",
	RoundEvent.Type.KITTY_TAKEN: "kitty_taken",
	RoundEvent.Type.PLAYED: "card_played",
	RoundEvent.Type.PASSED: "passed",
	RoundEvent.Type.TRICK_WON: "trick_won",
	RoundEvent.Type.ANNOUNCED: "cards_announced",
	RoundEvent.Type.ROUND_ENDED: "round_ended",
}
## Sound of a played bomb, used instead of the plain play sound.
const BOMB_NAME: String = "bomb_played"
## Sound of a played Rocket, used instead of the plain play sound.
const ROCKET_NAME: String = "rocket_played"
## Sound of a finished round the player's side won, once the landlord is known.
const ROUND_WON: String = "round_won"
## Sound of a finished round the player's side lost.
const ROUND_LOST: String = "round_lost"
## Sound of a meter rising past one of its marks.
const METER_ROSE: String = "meter_rose"
## Sound of a Cadre bought in the state store.
const STORE_BUY: String = "store_buy"
## Sound of one card counted in a scored play.
const SCORE_TICK: String = "score_tick"
## Sound of the Rate landing in a scored play.
const SCORE_RATE: String = "score_rate"
## Sound of the Zeal landing in a scored play.
const SCORE_ZEAL: String = "score_zeal"
## Sound of a change that raised the score.
const SCORE_CHIME: String = "score_chime"
## Sound of a change that cut the score.
const SCORE_CUT: String = "score_cut"
## Sound of the total counting up.
const SCORE_ROLL: String = "score_roll"
## Sound of the total landing.
const SCORE_LAND: String = "score_land"
## Sound of the total landing when it is large.
const SCORE_LAND_HEAVY: String = "score_land_heavy"
## Sound of a stamp landing. This and the MOTION_ sounds below belong to a motion;
## Audio.fill uses them only for events that have no sound of their own.
const MOTION_STAMP: String = "motion_stamp"
## Sound of a figure pulsing.
const MOTION_PULSE: String = "motion_pulse"
## Sound of a number counting.
const MOTION_COUNT: String = "motion_count"
## Sound of a page's pieces arriving.
const MOTION_ENTER: String = "motion_enter"
## Sound of a picture settling into place.
const MOTION_SETTLE: String = "motion_settle"
## Sound of hovering over a pressable control.
const MOTION_HOVER: String = "motion_hover"
## Sound of a figure flying across the screen.
const MOTION_FLY: String = "motion_fly"
## Sound of a villager picking up their cards.
const MOTION_WIND: String = "motion_wind"
## Sound of the ink wipe between screens.
const MOTION_WIPE: String = "motion_wipe"
## Sound of a banner crossing the table.
const CALLOUT_CUT: String = "callout_cut"
## Sound of the audit's dice.
const DICE_ROLL: String = "dice_roll"
## Sound of the Quota being met.
const QUOTA_MET: String = "quota_met"
## Sound of the Quota being missed.
const QUOTA_MISSED: String = "quota_missed"


## Returns the sound name for `event`. ROUND events use their round event's name; with
## `landlord` known, a finished round is reported as won or lost for the player.
static func name_for(event: RunEvent, landlord: int = Seats.NONE) -> String:
	if event.type != RunEvent.Type.ROUND:
		return RUN_NAMES[event.type]
	var round_event: RoundEvent = event.round_event
	if round_event.type == RoundEvent.Type.PLAYED and round_event.pattern != null:
		var type: Pattern.Type = round_event.pattern.type
		if type == Pattern.Type.ROCKET:
			return ROCKET_NAME
		if type == Pattern.Type.BOMB:
			return BOMB_NAME
	if round_event.type == RoundEvent.Type.ROUND_ENDED and landlord != Seats.NONE:
		var won: bool = (round_event.seat == landlord) == (RunLoop.PLAYER == landlord)
		return ROUND_WON if won else ROUND_LOST
	return ROUND_NAMES[round_event.type]


## True when `event` is the player playing cards.
static func played_by_player(event: RunEvent) -> bool:
	return (
		event.type == RunEvent.Type.ROUND
		and event.round_event.type == RoundEvent.Type.PLAYED
		and event.round_event.seat == RunLoop.PLAYER
	)


## True when a meter moving from `before` to `after` crosses upward through any of `marks`.
static func meter_rose(before: int, after: int, marks: Array[int]) -> bool:
	for mark: int in marks:
		if before < mark and after >= mark:
			return true
	return false
