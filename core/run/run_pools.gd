class_name RunPools
extends RefCounted
## Content pools and shop numbers, plus what one run may be offered from them. Built from the
## run's identity alone, so a loaded save rebuilds the same pools. The tutorial's counters hold
## only what its script gives them.

## Every debuff the round ladders draw from.
const DEBUFFS: DebuffPool = preload("res://data/run/debuff_pool.tres")
## Every boss: the officials, the risen villager and the New Landlord.
const BOSSES: BossPool = preload("res://data/run/boss_pool.tres")
## The Cadres the state store sells.
const STORE_CADRES: CadrePool = preload("res://data/run/cadre_pool.tres")
## The Cadres the black market sells.
const MARKET_CADRES: CadrePool = preload("res://data/run/market_pool.tres")
## Every Directive a run may be offered.
const DIRECTIVES: DirectivePool = preload("res://data/run/directive_pool.tres")
## The Campaigns the state store sells.
const STORE_CAMPAIGNS: CampaignPool = preload("res://data/run/campaign_pool.tres")
## The Campaigns the black market sells.
const MARKET_CAMPAIGNS: CampaignPool = preload("res://data/run/market_campaign_pool.tres")
## Every Reform the state store may offer.
const REFORMS: ReformPool = preload("res://data/run/reform_pool.tres")
## The state store's default counter numbers, before the stake and unlocks apply.
const STORE: ShopParams = preload("res://data/run/default_shop.tres")
## The black market's default counter numbers, before unlocks apply.
const MARKET: ShopParams = preload("res://data/run/black_market.tres")
## The audit's default numbers, before the stake applies.
const AUDIT: AuditParams = preload("res://data/run/audit.tres")
## The debuff ladder's default numbers, before the stake applies.
const LADDER: LadderParams = preload("res://data/run/default_ladder.tres")
## The black market's default plot stall.
const PLOT_CARDS: CardStallParams = preload("res://data/run/plot_stall.tres")
## The state store's default deck stall.
const DECK_CARDS: CardStallParams = preload("res://data/run/deck_stall.tres")

## Unlocked Cadres the state store may offer this run.
var store_cadres: Array[ModifierDef]
## Unlocked Cadres the black market may offer this run.
var market_cadres: Array[ModifierDef]
## Unlocked Directives this run may be offered.
var directives: Array[DirectiveDef]
## Unlocked Campaigns the state store may offer this run.
var store_campaigns: Array[CampaignDef]
## Unlocked Campaigns the black market may offer this run.
var market_campaigns: Array[CampaignDef]
## Unlocked Reforms this run may be offered.
var reforms: Array[ReformDef]
## The state store's numbers with the stake's slot cut and only the unlocked envelope kinds.
var store: ShopParams
## The black market's numbers with only the unlocked envelope kinds.
var market: ShopParams
## The audit's numbers with the stake applied.
var audit: AuditParams
## The debuff ladder's numbers with the stake applied.
var ladder: LadderParams
## The black market's plot stall.
var plot_cards: CardStallParams = PLOT_CARDS
## The state store's deck stall.
var deck_cards: CardStallParams = DECK_CARDS
## The stake's numbers, summed with those of every lower stake.
var stake: StakeDef


func _init(identity: RunIdentity) -> void:
	var tier: int = RunUnlocks.open_tier(identity)
	stake = RunStakes.total(identity.stake)
	store_cadres = RunUnlocks.cadres(STORE_CADRES.cadres, tier)
	market_cadres = RunUnlocks.cadres(MARKET_CADRES.cadres, tier)
	directives = RunUnlocks.directives(DIRECTIVES.directives, tier)
	store_campaigns = RunUnlocks.campaigns(STORE_CAMPAIGNS.campaigns, tier)
	market_campaigns = RunUnlocks.campaigns(MARKET_CAMPAIGNS.campaigns, tier)
	reforms = RunUnlocks.reforms(REFORMS.reforms, tier)
	store = RunStakes.shop(STORE, stake.store_slot_cut, RunUnlocks.envelopes(STORE.envelopes, tier))
	market = RunStakes.shop(MARKET, 0, RunUnlocks.envelopes(MARKET.envelopes, tier))
	audit = RunStakes.audit(AUDIT, stake)
	ladder = RunStakes.ladder(LADDER, stake)
	if identity.is_tutorial():
		_arrival(RunTutorial.SCRIPT)


## Sets up the tutorial's counters: one Cadre in the state store, only a plot card at the
## black market, and a ladder with no budget.
func _arrival(script: TutorialScript) -> void:
	# New arrays rather than clearing: an unlocked pool may be the shared constant array.
	var kept: Array[ModifierDef] = []
	for definition: ModifierDef in STORE_CADRES.cadres:
		if definition.id == script.store_cadre:
			kept.append(definition)
	store_cadres = kept
	market_cadres = []
	directives = []
	store_campaigns = []
	market_campaigns = []
	reforms = []
	store = script.store
	market = script.market
	ladder = script.ladder
	plot_cards = script.plot_cards


## Returns every unlocked Cadre of either counter, which reeducation may give in exchange.
func exchange() -> Array[ModifierDef]:
	return store_cadres + market_cadres
