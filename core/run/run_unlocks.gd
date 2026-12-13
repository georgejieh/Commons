class_name RunUnlocks
extends RefCounted
## Filters content pools by unlock tier. An item is open when its tier is at most the number
## of runs finished before this run started (saved in its identity). Non-full runs such as the
## demo open every tier below the wild-rank tier. Lookups by ID still use the whole pools, so a
## held item always works. Debuffs have no tier.

## A tier above every real tier: everything is open.
const ALL_OPEN: int = 1 << 30
## Tier of the items that make ranks wild. Non-full runs stop below it.
const WILD_TIER: int = 4
## The last tier an item carries, opened after five finished runs.
const LAST_TIER: int = 5


## Returns the highest tier open to the run.
static func open_tier(identity: RunIdentity) -> int:
	return identity.finished_runs if identity.is_full() else WILD_TIER - 1


## Returns the finished runs still needed before `unlock_tier` opens, 0 once it is open.
static func runs_left(unlock_tier: int, finished_runs: int) -> int:
	return maxi(unlock_tier - finished_runs, 0)


## Returns the pool's Cadres whose unlock tier is at most `max_tier`.
static func cadres(pool: Array[ModifierDef], max_tier: int) -> Array[ModifierDef]:
	return pool.filter(func(item: ModifierDef) -> bool: return item.unlock_tier <= max_tier)


## Returns the pool's Campaigns whose unlock tier is at most `max_tier`.
static func campaigns(pool: Array[CampaignDef], max_tier: int) -> Array[CampaignDef]:
	return pool.filter(func(item: CampaignDef) -> bool: return item.unlock_tier <= max_tier)


## Returns the pool's Directives whose unlock tier is at most `max_tier`.
static func directives(pool: Array[DirectiveDef], max_tier: int) -> Array[DirectiveDef]:
	return pool.filter(func(item: DirectiveDef) -> bool: return item.unlock_tier <= max_tier)


## Returns the pool's Reforms whose unlock tier is at most `max_tier`.
static func reforms(pool: Array[ReformDef], max_tier: int) -> Array[ReformDef]:
	return pool.filter(func(item: ReformDef) -> bool: return item.unlock_tier <= max_tier)


## Returns the pool's envelope kinds whose unlock tier is at most `max_tier`.
static func envelopes(pool: Array[EnvelopeDef], max_tier: int) -> Array[EnvelopeDef]:
	return pool.filter(func(item: EnvelopeDef) -> bool: return item.unlock_tier <= max_tier)
