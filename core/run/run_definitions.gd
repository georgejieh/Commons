class_name RunDefinitions
extends RefCounted
## Lookup tables of every definition a run names by ID, built once from RunPools' whole
## pools. Read-only. Shop counters use the pool they were given, not these tables.

## Every debuff, Cadre and boss by ID.
static var modifiers: Dictionary[String, ModifierDef] = _modifiers()
## Every Directive by ID.
static var directives: Dictionary[String, DirectiveDef] = _directives()
## Every Campaign of both counters by ID.
static var campaigns: Dictionary[String, CampaignDef] = _campaigns()
## Every Reform by ID.
static var reforms: Dictionary[String, ReformDef] = _reforms()


static func _modifiers() -> Dictionary[String, ModifierDef]:
	var found: Dictionary[String, ModifierDef] = {}
	var every: Array[ModifierDef] = (
		RunPools.DEBUFFS.debuffs
		+ RunPools.STORE_CADRES.cadres
		+ RunPools.MARKET_CADRES.cadres
		+ RunPools.BOSSES.all()
	)
	for definition: ModifierDef in every:
		found[definition.id] = definition
	return found


static func _directives() -> Dictionary[String, DirectiveDef]:
	var found: Dictionary[String, DirectiveDef] = {}
	for definition: DirectiveDef in RunPools.DIRECTIVES.directives:
		found[definition.id] = definition
	return found


static func _campaigns() -> Dictionary[String, CampaignDef]:
	var found: Dictionary[String, CampaignDef] = {}
	for definition: CampaignDef in (
		RunPools.STORE_CAMPAIGNS.campaigns + RunPools.MARKET_CAMPAIGNS.campaigns
	):
		found[definition.id] = definition
	return found


static func _reforms() -> Dictionary[String, ReformDef]:
	var found: Dictionary[String, ReformDef] = {}
	for definition: ReformDef in RunPools.REFORMS.reforms:
		found[definition.id] = definition
	return found
