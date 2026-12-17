# Architecture

This file changes in the same commit as any architecture change. Decisions and their reasons are in [adr/](adr/); commands are in [DEVELOPMENT.md](DEVELOPMENT.md) and coding rules in [CODE_STANDARD.md](CODE_STANDARD.md).

Commons is a roguelike built on Fight the Landlord. A run lasts several Years of three Sets each (small, large and boss), which the player sees as Quotas; a Set is a series of rounds against two villager bots, and the player visits two shops between Sets.

## Layers

Dependencies run one way: `ui` → `game` → `core`. `core` may read definitions from `data`. Nothing in `core` references `game` or `ui`.

| Folder | Holds |
| --- | --- |
| `core/` | Pure logic: the card model, rules, bots, modifiers, scoring and the run. No nodes, scenes, autoloads, I/O or runtime `load()` |
| `data/` | Resource definitions (`.tres` and their scripts) and the string table |
| `game/` | The bridge between `core` and the scenes: the run controller, saves, sessions, audio, art stages and input |
| `ui/` | Scenes, screens, the table, themes and motion |
| `art/`, `audio/`, `shaders/` | Assets. Art direction is in [../art/STYLE.md](../art/STYLE.md) |
| `tests/` | gdUnit4 suites (see Tests) |
| `native/` | The Rust search library and its bridge to the engine, built by `tools/build_native.sh` ([native/README.md](../native/README.md)). Sources never ship; the built library ships beside the game |
| `tools/` | Headless harnesses, checks and asset scripts. Never shipped |

`core/` has one folder per subject: `model/` (cards, deck, hands), `rules/`, `bots/`, `modifiers/`, `scoring/`, `campaigns/`, `reforms/` and `run/`.

`core/` holds the arithmetic of a villager's ranking and never calls the native library; `game/bots/` makes the call. The game ships for Windows and Linux on x86_64 only, and `native_search.gdextension` lists those two.

### Rules that keep the layers apart

| Rule | Enforced by |
| --- | --- |
| `core/` and `data/` use no nodes, scenes, autoloads, file access, runtime `load()`, non-math engine singletons, global random functions, array shuffle or `tr()`, and preload only from `core/` and `data/` | `LayerCheck` (`tools/layer_check.gd`), run by `tests/unit/test_layering.gd` |
| Card enhancements, seals and stamps change only through `CardModifiers` | `LayerCheck` |
| `ui/` never names the run loop, the round or their mutators, and never calls `run_loop()` or `state_copy()` | `UiBoundaryCheck` (`tools/ui_boundary_check.gd`), run by the test suite |
| Every project script compiles | `ScriptCheck` (`tools/script_check.gd`), run by the test suite |
| Player-facing text comes from the string table; font sizes in `ui/` come from `TextSize` | `tests/unit/test_text_scan.gd` |
| The autoload list is exactly the one below | `test_autoloads.gd` |
| Formatting and lint | `tools/lint.sh` and the commit hook |

Every export preset packs `all_resources` with one exclude filter: the development add-ons (`addons/godot_ai`, `addons/gdUnit4`), `tools/`, `tests/`, `docs/`, `design/`, `reports/`, `build/`, art and sound working files and local tooling files. Godot packs any JSON file as a resource, so working files must be named in the filter. `tools/pack_check.py` fails an exported pack that holds a forbidden path; CI and the release run it on every export.

## Cards and rules

`core/rules/` decides what is legal. Everything works on rank counts, so suits never affect legality.

| Class | Job |
| --- | --- |
| `RuleSet` | Frozen legality parameters, built from a `RuleParams` Resource (`data/rules/default_rules.tres`) |
| `Pattern` | One play as ranks, with a comparison key fixed at construction |
| `Classifier` | Reads one `Pattern` from a count vector in constant time ([ADR 0007](adr/0007-classifier-rules.md)) |
| `PlayComparator` | Decides whether one play beats another |
| `MoveGenerator` | Lists every legal `Pattern` for a hand |
| `CardSelection` | Maps a `Pattern` to card instances, and a player's picked cards back to a `Pattern` |
| `Dealer`, `DealResult` | Deals a deck into hands and the kitty |
| `Bidding`, `LandlordSeat` | Calling and grabbing the landlord's seat, and who holds it across a Set |
| `RoundState` | One round. `apply()` is its only mutator; it returns a reason code or emits `RoundEvent`s |

Patterns store printed (base) ranks. Only the comparison key uses the effective rank, so chains stay adjacent in base ranks whatever a modifier does to rank order. The key comes from each seat's standings (`SeatRules.standing_for`), a scale every seat shares, so plays made under different rank orders compare fairly ([ADR 0008](adr/0008-rank-modifiers.md), [ADR 0039](adr/0039-cadres-work-for-the-household.md)).

`RoundState.read_play()` reads cards against the table without playing them, and `apply()` plays through the same reading, so a preview and a play always agree.

### Wild ranks

A wild rank's cards can stand in for other ranks ([ADR 0029](adr/0029-wild-ranks.md)). A `Pattern` is then a reading: `counts()` gives the ranks the cards stand for and `spent_counts()` the printed ranks of the cards spent (`Pattern.spent`, empty when there is no stand-in). Comparison uses the reading; removing cards from a hand, counting seen cards and scoring Grain use the cards.

| Class | Job |
| --- | --- |
| `WildSupply` | Splits a hand into natural and wild cards and spends a reading from them |
| `Readings` | Every legal reading of one set of cards, strongest first, and validation of a named reading |
| `PlayPlacement` | The rank each physical card stands for, used for scoring and for the label beside a stand-in |
| `RunWild`, `ReadingCodec` (`core/run/`) | Draw a new wild rank; save and validate a reading in the record |

- Wild ranks are stored in `RunState.wild_ranks` (at most two) and apply to the player's seat alone through `SeatRules.set_wild_ranks`; every item that makes a rank wild belongs to the player.
- `MoveGenerator.generate(..., lean = true)` leaves out readings that bots never need; bots and rollouts use lean generation, the round never does.
- When cards can be read more than one way, `RoundAction.reading` names the reading, and `ReadingPicker` asks the player.

### The information boundary

A bot receives only a `SeatView`: a `PublicView` plus copies of its own hand and the deck's card counts, so a bot can neither see another seat's hand nor change the round through its view.

The player's view may also carry an `InfoView` from an item that reveals information (`RunLoop.player_view()`, `RunLoop.bid_info()`); bots' views never do.

**Invariants.** Legality depends only on rank counts. Never give a bot anything but a `SeatView`. Keep comparison on the shared standings, not on a seat's own order.

## Bots

`Bot` (`core/bots/`) is the only way the game asks for a bid, a need or a tier's policy play, in the run, the tournament and the tutorial alike. A villager's play in the game and the tools goes through `PlayRanker` (`game/bots/`), which builds on that policy play and may take another from a ranking. Bots stay pure: nothing in `core/` calls the native library or touches a thread, a `BotBudget` carries an injected clock, and a `BotRationale` code stands in for debug text, whose words live in `tools/` ([ADR 0009](adr/0009-bots-and-the-core-boundary.md)).

| Tier | Built from |
| --- | --- |
| Easy | `GreedyPolicy` |
| Medium | `LeadPolicy`, `FollowPolicy` and `BidPolicy` over a `BotPosition`, with 2s and jokers as controls |
| Hard | Medium plus card counting (`UnseenCards`, `Controls`), endgame blocking and seat roles (`SeatRole`) |
| Expert | The Hard policy, and a play above it when its ranking, on deals inferred from the plays so far, finds that play stronger |

- `HandDecomposer` finds the fewest plays that empty a hand; `CandidateScorer` values a candidate by the hand it leaves, with numbers from `BotWeights` (`data/bots/default_weights.tres`).
- `BotTable` holds the deciding seat's rules and every other seat's, so a bot reasons about rivals under their own rules (`BotTable.of_seat`, `as_seat`, `BombedSide`).
- `BotConfig` holds a tier and traits, built from a `Personality` (a tier, five trait levels, and the hand types the villager likes with a level for how much) through `PersonalityTable`. `PlayerStyle.mirror` sets a mirroring villager's liking from the player's hand types.
- `SlackPolicy` is how a teammate free-rides; `AidChoice` picks what a teammate gives for the Mutual Aid Campaign. Bots never use Campaigns.
- `SelfPlay` plays bots against each other through the real `RoundState`, so harnesses measure the game's own rules.
- `SearchReference` is the rollout and the dealing of the unseen cards in GDScript, kept as what the native library is checked against.

**Choosing from a ranking** ([ADR 0050](adr/0050-native-search.md)). Every villager that is not scripted ranks its plays and chooses from the ranking by its traits. `PlayRanking` (`core/bots/`) holds the decision: the tier's policy play first, then one play for each group of plays that differ only in their kickers, then a pass when following. Once the library has rolled the plays out, it reads each play's deals, wins and room and makes the win estimates. `PlayChoice` takes the play of highest worth: its win estimate, plus the villager's liking for its hand type (`BotConfig.liking`), plus, for a peasant, the room weight (`BotConfig.room_weight`, from cooperation, loyalty and the grudge against the teammate) times the room the play leaves its side. The policy's play wins ties, and a play that empties the hand is taken without a ranking. Only Expert takes a play whose estimate stands above the policy's, and only when it wins by `expert_margin` of the deals; for the other tiers no estimate counts above the policy's, so they leave their own play for a liked hand type or for room alone. A decision that no trait could change is not ranked. The rollouts are the library's: Expert deals the unseen cards weighed by the plays so far, the other tiers deal them uniformly, and the budget, first round and plays kept are in `BotWeights`.

**The native library.** `native/search` is Rust with no engine dependency: move generation, the Medium policy, the rollout, dealing the unseen cards, ranking by halving the plays left, and the room a peasant's play leaves its side. `native/search_gd` exposes it to GDScript as `NativeSearch`, loaded through `native_search.gdextension` from `native/bin/`, which git ignores. `bash tools/build_native.sh` builds it; CI and the release build it before the tests and the export. Its tests replay rollouts recorded from `SearchReference`. `PlayRanker` finds the class by name with `ClassDB`, so every script compiles without the library. Without it the first ranking logs an error that names the build command, and villagers play their tiers' policy plays.

**Ranking off the main thread** ([ADR 0030](adr/0030-searched-decisions.md)). The loop stops at `RunLoop.Awaiting.VILLAGER_SEARCH` for each villager that is not scripted and has a legal move, and hands out a `SearchRequest` of copies. In the tree, `RunController` has `VillagerRankings` start a `PlayRanker` on the request: `SearchEncoding` writes the decision as packed arrays and `NativeSearch.begin_rank` ranks on a thread of the library's own, which never calls into the engine. `_process` polls it, and the play returns through `RunLoop.villager_play`. GDScript calls the library from the main thread only; a tool that plays on worker threads sets `PlayRanker.relay`, and `WorkerPool` serves the workers' rankings from the calling thread. With `RunController.live_search = false`, as in tests and harnesses, or outside the tree, `PlayRanker.decide` blocks on the calling thread and gives the same play.

Tier strength is measured as [ADR 0010](adr/0010-measuring-tiers.md) and [ADR 0011](adr/0011-tier-strength-bar.md) describe.

**Invariants.** A ranking chooses among the legal moves the bots consider and a pass. A trait can take a play the policy's gates hold back, such as a bomb the policy would save, but a liking never counts for a bomb on the partner's play: only a win estimate or spite takes the trick from the partner that way. A bot never reads the run's deck: unseen cards are counted from `SeatView.deck_counts`.

## Modifiers and content

Every Cadre, debuff and boss twist is a `ModifierDef` Resource whose behaviour is a small `ModifierEffect` script in `core/modifiers/effects/`, registered by ID in `EffectRegistry`. `ModifierValidator` checks each definition against the hook list, its effect and the string table. Offer pools are in `data/run/` (`cadre_pool.tres` holds collective Cadres, `market_pool.tres` private ones).

| Kind | Definition | Behaviour | Data |
| --- | --- | --- | --- |
| Cadre (held in slots) | `ModifierDef` | `ModifierEffect` | `data/modifiers/` |
| Debuff ([ADR 0023](adr/0023-debuff-pool.md)) | `ModifierDef` | `ModifierEffect` | `data/modifiers/` |
| Boss twist | `ModifierDef` | `ModifierEffect` | `data/modifiers/bosses/` |
| Directive (raises hand levels) | `DirectiveDef` | none | `data/modifiers/directives/` |
| Campaign (one use) | `CampaignDef` | `CampaignEffect` (`core/campaigns/effects/`, `CampaignRegistry`) | `data/modifiers/campaigns/` |
| Reform (permanent) | `ReformDef` | `ReformEffect` (`core/reforms/effects/`, `ReformRegistry`) | `data/modifiers/reforms/` |
| Envelope (a pack) | `EnvelopeDef` | none | `data/modifiers/envelopes/` |

### The stack and its hooks

`ModifierStack` runs hooks in one order: active Cadres in slot order, then active debuffs in ladder order, then the boss twist. A modifier runs only on the hooks its definition lists (`Hooks.ALL`). Each hook takes one typed context from `core/modifiers/contexts/`:

| Hook | Context | Runs |
| --- | --- | --- |
| `build_ruleset` | `RulesetContext` | When a seat's `RuleSet` is rebuilt |
| `build_rank_map` | `RankMapContext` | When a seat's rank order is rebuilt |
| `on_deal` | `DealContext` | After each deal |
| `round_start` | `RoundContext` | At a round's start, before the plot swap |
| `play_scored` | `PlayContext` | For each play scored, previews included, so it must not change state |
| `card_scored` | `CardContext` | For each card a play scores |
| `turn_taken` | `TurnContext` | After every real play or pass; all counting happens here |
| `round_end` | `RoundContext` | At a round's end, before banking |
| `set_end` | `SetContext` | At a Set's end |
| `shop_open` | `ShopContext` | When the shops open |
| `meter_change` | `MeterContext` | On every meter change, through `RunMeters.apply` |
| `audit` | `AuditContext` | When the audit's chance is worked out |
| `need_settled` | `NeedContext` | After the Commons is split and audited ([ADR 0032](adr/0032-second-content-wave.md)) |

`SeatRules` caches each seat's `RuleSet`, rank order and standings (`Standing`), rebuilt when a modifier changes, a round starts or a bomb lands; `RoundState` calls `refresh()` before each action.

**Whose seat a modifier acts for** ([ADR 0039](adr/0039-cadres-work-for-the-household.md)). A Cadre and a Reform's rule work for the household that holds them. `SeatScope` decides this once and `ActiveModifier` reads its reach from the definition, so the stack skips entries whose reach excludes the context's seat and no effect carries its own guard. Debuffs and boss twists reach every seat.

**A Cadre's memory.** `RunState.cadre_memos` (`CadreMemos`) holds each Cadre's run state as a `CadreMemo`. The stack binds the memo, parameters and holder seat onto the effect when it is built, so no effect touches `RunState`. An effect that fires calls `memo.fire()`, which the loop logs as `CADRE_FIRED`.

**Campaigns and Reforms.** `RunCampaigns` and `CampaignRound` (round effects, rebuilt by replay) carry Campaigns. `RunReforms` is the only place the run asks a Reform anything (slots, envelope choices, wild ranks, table rules such as `BigBombsRule`); a Reform's effect only answers questions from its parameters.

**Debuffs and bosses.** `DebuffLadder` draws a Set's debuffs at its start on the debuff stream, at most one per round after the first, under a severity budget from `LadderParams` (`data/run/default_ladder.tres`, [ADR 0013](adr/0013-ladder-budget-reserve.md)); debuffs stack through the Set. `RunDebuffs` holds what a round's debuffs do outside their hooks. `Bosses.choose` picks a boss Set's boss: the New Landlord in the last Year, a risen villager in some Years, otherwise an official.

**Invariants.** Behaviour lives in effect scripts, never in `.tres` files. Modifier parameters are integers; fractions are stored in hundredths and read through `ModifierEffect.fraction`. `play_scored` must stay read-only. Offers are filtered by `unlock_tier` through `RunPools` ([ADR 0025](adr/0025-meta-progression.md)).

## Scoring

`Scorer` (`core/scoring/`) scores a play as Grain × Rate × Zeal from `ScoreParams` (`data/scoring/default_scoring.tres`, [ADR 0020](adr/0020-grain-rate-zeal.md)). Grain is the scored cards' rank values plus hooks' additions; Rate comes from the hand type and its level (`HandLevels`); Zeal starts at 1 and changes through card marks and hooks, additive then multiplicative. `ScoreBreakdown` holds a play's figures.

A real play also records a `ScoreTrail` of `ScoreStep`s: each figure a card, level, mark or modifier moved, in order. The stack feeds the trail, so no effect knows of it; the steps reach the table on `PLAY_SCORED` events and are never saved.

`RoundScoring` (`core/run/`) scores each play and previews a selection through the same path, so the projected score equals the scored one. At a round's end `RoundTotals` applies round multipliers and the losers' stakes ([ADR 0047](adr/0047-a-round-has-stakes.md)); `RoundBanking` banks the landlord's total and pools the peasants' into the Commons, which `Banking` splits by declared need.

Card marks (stamps and enhancements) are kept per deck card in `CardMarks` and applied through `CardModifiers` at each deal ([ADR 0041](adr/0041-marks-on-deck-cards.md)); `SurplusPay` pays coupons for Surplus cards.

**Invariants.** Recording the trail never changes a score, and the steps applied in order give the play's total. Previews never change state.

## The run

`core/run/` is the largest folder. Its main pieces:

| Class | Job |
| --- | --- |
| `RunState` | Everything a run needs to resume, held as JSON-safe values; the player's items are a `RunInventory` |
| `RunLoop` | The state machine and the one command surface: every `player_*` command and when it is accepted |
| `RunShopVisit` | The shops between Sets and their commands |
| `RoundSettlement` | A round's end: stakes, banking, the Commons split and the audit |
| `QuotaClose` | A Set's end: reward or Famine, the village's fates, memory, corruption and Denunciation |
| `RunSeating` | Seats the roster's families and the boss for a Set |
| `RunRecord` | The checkpoint plus the commands since (see Saves) |
| `RunEvent`, `SetLog` | The run's event log |

The player sits in seat 0 and acts through commands such as `player_bid`, `player_play` and `player_need`; `advance()` runs the bots until the player is needed. `RunLoop.Awaiting` names what the loop waits on, and a command it is not waiting for returns a reason code and changes nothing.

### Run states

`RunFlow` holds the run's states and the one table of moves between them; any other move returns a reason code and changes nothing. `RunState.phase` records where the run stands. `tests/unit/test_run_flow.gd` checks this diagram against the table.

```mermaid
stateDiagram-v2
    [*] --> RUN_START
    RUN_START --> SET_INTRO
    SET_INTRO --> BIDDING
    BIDDING --> BIDDING
    BIDDING --> ROUND_PLAY
    ROUND_PLAY --> ROUND_END
    ROUND_END --> BIDDING
    ROUND_END --> ROUND_PLAY
    ROUND_END --> SET_END
    ROUND_END --> RUN_END
    SET_END --> SHOP
    SET_INTRO --> ROUND_PLAY
    SET_END --> REEDUCATION
    SET_END --> RUN_END
    SHOP --> SET_INTRO
    SHOP --> YEAR_END
    SHOP --> RUN_END
    YEAR_END --> SET_INTRO
    YEAR_END --> RUN_END
    REEDUCATION --> SET_INTRO
    REEDUCATION --> YEAR_END
    REEDUCATION --> RUN_END
    RUN_END --> [*]
```

Bidding loops on itself for a redeal. A round goes back to bidding when the landlord lost, and straight to play when the landlord keeps the seat (`KeptSeat` tells the table). Reeducation replaces a Set's shop visit, and the run can end wherever a meter moves.

### Sets, Quotas and Years

`SetConfig` reads the run's shape (Years, rounds per Set, rewards, one target per Set) from `SetParams`: `data/run/default_sets.tres` for a full run, `demo_sets.tres` for the demo. `RunLoop.target()` is the curve's target, then any boss's change, the norm earned by overfulfilment and any raise from the family's file.

A round: deal a fresh deck on the deal stream (`Deck`, `Dealer`; `DeckOrder` for the Unplanned Economy Reform), bid, optionally swap cards with the private plot (`PlotSwap`, [ADR 0014](adr/0014-plot-card-identity.md), [ADR 0038](adr/0038-plot-swaps-last-one-round.md)), play, then settle. A Set ends when its target is met (only what reaches the player counts) or its rounds run out.

### Meters, Resentment and the Commons

- **Meters.** Famine and Denunciation are defined by `MeterTable` (`data/run/meters.tres`): bands, death thresholds and one `MeterSource` row per cause. Every change goes through `RunMeters.apply` or `RunMeters.lower`, which run the `meter_change` hook, log `METER_CHANGED` and fire the mid-band setbacks once per crossing: rationing (fewer shop slots) and reeducation ([ADR 0019](adr/0019-reeducation-setback.md)). A meter at its death threshold ends the run.
- **Resentment** (`Resentment`, `data/run/resentment.tres`) is what the village holds against the player. Black market purchases, private Cadres held at a Set's end, grabbing a villager's seat and scoring cards with the player's own stamp raise it. At a Set's end it raises Denunciation along one curve; at a round's start it sets each bot's grudge against the player.
- **Declared need and the audit.** Each peasant declares a need before the Commons is split. `NeedAudit` rolls one die per declaring seat on the audit stream (`AuditParams`, `data/run/audit.tres`); a caught lie is paid nothing ([ADR 0047](adr/0047-a-round-has-stakes.md)) and raises Denunciation, the player's or the villager household's own.
- **Free riding.** `FreeRiding` lowers a teammate's effort when the player takes more than a fair share of the Commons; a slacking bot plays `SlackPolicy`.
- **The unheld seat.** Quotas in a row without holding the landlord's seat raise Famine after a grace period ([ADR 0031](adr/0031-the-unheld-seat.md)).

### The village and villagers

`data/villagers/village.tres` is a `VillageBook` of families (`FamilyDef`, in `data/villagers/families/` and `youth/`): a personality, voice, portrait, speech, unlock condition and trait shifts. `tools/make_families.py` generates these files from one table.

| Class | Job |
| --- | --- |
| `Roster` | Who is in the village; `Roster.prepare_set` seats two families with their `BotConfig`s |
| `RunNames`, `VillageDrift` | Given names, and families' drift between generations ([ADR 0028](adr/0028-names-and-generations.md)) |
| `VillagerStates` | Each household's hunger and watch, and how they change its play ([ADR 0048](adr/0048-villagers-go-hungry-and-are-watched.md), [ADR 0049](adr/0049-a-villagers-state-shows-in-its-play.md)) |
| `TraitShifts` | Traits a family takes while a meter is in a band ([ADR 0043](adr/0043-handicap-hungry-honesty-and-kitty-sight.md)) |
| `VillageFates` | Starvation and deposing at a Quota's end |
| `VillageMemory` | How the player treated each family, carried across runs |
| `PlayerStyle` | The player's style, mirrored by the New Landlord boss and by Deng |
| `SummaryFold`, `ObservationFold` | Fold each round's events into the `SetSummary` and the dossier's `Observations` ([ADR 0012](adr/0012-set-summary-counts.md)) |

Their numbers are in `data/villagers/`; villager speech is in `data/ui/speech_book.tres` and `speech_rules.tres`.

### Shops

After a Set, `RunLoop.open_shop()` opens two counters, both `RunShop` with different `ShopParams`: the state store (`data/run/default_shop.tres`) and the black market (`black_market.tres`). `RunShopVisit.open` draws their stock on the shop stream in a fixed order: Cadres, then plot cards (`PlotStall`), Directives, Campaigns (`CampaignCounter`), Reforms (`ReformCounter`) and envelopes (`EnvelopeCounter`, contents by `EnvelopeContents`), so a new kind of offer drawn last changes nothing before it. The deck stall (`DeckStall`, [ADR 0042](adr/0042-deck-exchange.md)), card-marking desks (`MarkDesk`), plot upgrades (`PlotUpgrades`) and selling back ([ADR 0040](adr/0040-selling-cadres-and-campaigns.md)) live here too.

Stock is never saved: every purchase, reroll and sale is a record command, so a save made in the shops replays the visit and draws the same stock. Black market purchases add Resentment. Screens read a counter through `ShopDesk` (`game/run/`).

### What a run starts with

`RunStarter` (`game/run/`) builds every run from a `RunRequest`: full run, demo or tutorial, seed, household (`HouseholdDef`, `data/run/households/`), stake (`StakeDef`, `data/run/stakes/`) and lineage. In `core/run/`, `RunPools` and `RunUnlocks` apply the profile's unlocks, `RunStakes` the stake's numbers, `RunOpening` the household, and `RunLineage` what a finished run leaves the next ([ADR 0025](adr/0025-meta-progression.md)). `RunIdentity` records the run's ID, kind and generation, so Continue rebuilds the right kind.

### Corruption

Corruption is one hidden profile value that rises across runs with the player's acts and changes the art ([ADR 0018](adr/0018-escalating-corruption.md)). `CorruptionEvents` lists a finished Quota's acts by the weights in `data/run/corruption.tres`; `ProfileCommits` adds them to the profile; the Commons ending resets it. Nothing shows the value itself.

### Endings

`Endings` works out how a run ended from the final `RunState` alone, so a save loaded at `RUN_END` gives the same page ([ADR 0024](adr/0024-endings.md)): a death, or an ending picked from the meters, the final Year's class (`YearClass`) and Resentment, with an `EpilogueLine` for each living family. `EndingView` (`game/run/`) carries it to `EndingScreen`.

**Invariants.** Only `RunLoop` changes run state, and only through its commands and `advance()`. Every random draw goes through a named stream. Anything a replay can rebuild (stock, envelope contents, round effects, villager takes) is not saved.

## Randomness

Each run has one `RandomStreams` with independent named streams (deal, shop, debuff, ai, events, cosmetic, audit, names). A stream's seed hashes the run seed with its name, so adding a stream never disturbs the others. `core/` code takes a `RandomStream`, never an engine generator. States serialize as text, because JSON numbers cannot hold 64 bits.

Envelope contents, the table's brigade notices and the work team's lines draw from generators seeded for that purpose alone, so they shift no other draw.

**Invariant.** Global random functions and array shuffle are forbidden in `core/` and `data/` (`LayerCheck`). A new draw on an existing stream changes every later draw on it, so add a stream, or draw last, when adding content.

## Saves and migrations

A run save holds a `RunRecord`: the `RunState` where the loop last stood at a checkpoint (a Set's start or end) and the player's commands since. The loop is deterministic, so `RunRecord.resume()` replays those commands and rebuilds any moment exactly, mid-round included, without serializing `RoundState`. A command that no longer applies makes `resume()` return null. `RunLoop.on_boundary` is called after every state move, and `RunController` saves after every boundary and accepted command, so quitting at any moment loses nothing.

- **Searched decisions.** A villager's ranked play can depend on the library's build, so `SearchedDecisions` records the play of every villager that is not scripted in `RunRecord.decisions`, and a replay reuses them without ranking again ([ADR 0030](adr/0030-searched-decisions.md)).
- **Content changes.** Each save carries a `ContentStamp` (`game/run/`): the game's version and a hash of every pool a run draws by slot. A save whose stamp differs, or whose commands no longer apply, resumes at its checkpoint with the later commands dropped ([ADR 0033](adr/0033-saves-across-content-changes.md)).
- **Migrations.** `RunRecordMigrations.migrate_from_N` brings a save from schema N to N + 1, one step per version, and `RunRecordCheck` validates the result. The current version is `SaveService.SCHEMA_VERSION`. The profile has its own steps in `Profile` (`game/save/profile.gd`).

`SaveService` (`game/save/`) does the file work, since `core/` has no I/O. It writes to a temporary file, renames it into place and keeps the old file as a `.bak`; loading falls back to the backup when the main file is missing or invalid and returns a `SaveLoad` with a notice for the player. A newer version's save or an unreadable file is never deleted, only renamed aside ([ADR 0037](adr/0037-stability.md)).

The profile (`user://profile.json`, `ProfileData`) holds what lasts across runs: memory, generation, history, lineage, stakes, corruption, seen tips, surname, drift and the family's file. Two files cannot be written as one, so `ProfileCommits` makes each profile write idempotent (a Quota by run ID and number, a finished run by ID) and retries a failed write later.

**Invariants.** Replay assumes the same rules and bots as when the save was written; any change to what a command or a draw means needs a schema step or a content stamp change. Add a migration for every new `RunState` field.

## The family's file

Cheating is noticed and never blocked ([ADR 0022](adr/0022-the-file-and-unofficial-builds.md)). A figure changed from outside the game is accepted and the run plans from it.

- **In `core/`.** A changed figure enters the record as a `books` command (`RunLoop.player_books`), so a reload keeps it. `RunCorrections` holds each reported figure against the true one; `RunBooks` (`RunState.books`) stores the result, raising later targets and prices, or hiding a figure that was lowered. Numbers are in `data/run/books.tres`.
- **In `game/file/`.** `FileWatch`, owned by the `RunController`, runs the detectors before each command: `SecondBook` (an obscured copy of the figures), the save's seal (`SaveSeal`) and `BaitLedger` (a plain-text coupon file beside the save). A mismatch acts only in a release build's full run with a profile (`FileMode`); elsewhere it logs `COMMONS FILE MISMATCH`.
- **In the profile.** `ProfileFile` adds a `FileEntry` once per offence; entries raise corruption and every later run's targets. Only deleting the profile clears them.
- **On screen.** `BooksNotice` (`ui/screens/`) reports a correction. `ShownFigures` (`game/run/`) is the one place that decides how a figure shows, so a hidden figure is hidden everywhere.

**Invariant.** The penalty is permanent, so honest paths must never trip a detector: `tools/test.sh` fails on any `COMMONS FILE MISMATCH` line, and a tool or test that changes a figure behind the controller calls `RunController.reseal_book()`.

## Logs, sessions and stability

[ADR 0037](adr/0037-stability.md) covers this section.

- **Logs.** The engine writes `user://logs/commons.log` and rotates it. `GameLog` (`game/session/`) adds the game's own lines, each starting `Commons: `; no line holds a family name or anything typed.
- **The session file.** `SessionFile` (`user://session.json`) holds a heartbeat, so one copy can tell that another is open or that the last one stopped.
- **The launch gate.** `LaunchGate` (`ui/`) runs before `App` opens, on a real launch only. A stale session file means the last session crashed: `CrashKeep` copies the saves and the last game log into `user://crashes/` and the title says where. A live file means another copy is open, and the gate asks before opening.

## The player's files and the sandbox

The player's files are the run save (`user://run.json`) and its backup, the bait ledger, the profile (`user://profile.json`), the settings (`user://settings.cfg`), the session file, logs and crash folders.

`SavePaths` (`game/save/`) holds the one test for a launch of the game itself: a tree with no script running it. `LaunchGate`, `Saves` and `Settings` use it. Anything else (tools, playtest walks, the test run) keeps its default run save, backup, ledger, profile and settings under `user://tools/` (`SavePaths.SANDBOX`); a path it names for itself still wins. A tool that needs folders of its own takes them through `WalkProfile` (`tools/walk_profile.gd`), also under `user://tools/`.

In tests, `Saves.use_run_path` moves the run save and the profile together, and each suite keeps its files in a `TestFolder` (`tests/support/`) under `user://tests/<process id>/`. The test run uses its own settings file (`COMMONS_SETTINGS`) and sends the engine log to `logs/tools/`.

**Invariant.** No tool, test or script-run tree may read or write the player's files. Any new file the game writes must take its path through `SavePaths`.

## Events and the presentation boundary

**The event log.** Everything the loop does is recorded as a `RunEvent`; round play is wrapped as `ROUND` events holding `RoundEvent`s. `SetLog` holds the current Set's events and is cleared when the next Set starts. A view listens through `RunLoop.set_log` and receives every event in order. Memory, epilogues and the New Landlord read folded summaries, never raw logs.

**The controller.** `RunController` (`game/run/`) is the only way the UI touches a run ([ADR 0017](adr/0017-demo-first-2d-3d-comparison.md)). It owns the `RunLoop`, its `SaveService` and its `FileWatch`. Each command re-emits the loop's events as `event_emitted`, then `awaiting_changed`; a refused one emits `command_refused` and changes nothing.

**Read-only views.** A screen reads the run through views the controller builds over each run. Each is a `RefCounted` that reads the loop and hands out copies:

| View | Class | Gives |
| --- | --- | --- |
| `run` | `RunView` | The state's scalars and copies of collections |
| `texts` | `RunTexts` | Names, rules and prompts of the run's items |
| `figures` | `RunFigures` | Rewards, costs, slots, the target, the audit's chance, hand levels |
| `table` | `RunTableView` | The round in play as the player sees it |
| `items` | `RunItemsView` | What is held and in force |
| `store` | `RunStoreView` | The shops this visit |
| `seats` | `RunSeatsView` | Who sits where, their names, voices, states, and how the run ended |

GDScript has no read-only reference, so each view's own code is the guard. `run_loop()` exists for tests and tools only.

**The hand model.** `HandModel` (`game/hand/`) is the player's hand as the table sees it: the selection, how it reads, its projected score and the hint. Selection is local to the view; playing goes through `RunController`.

**Invariants.** Presentation never mutates game state; it sends commands and renders events. The run's state runs ahead of the event queue, so the table renders from events and reads the run only when its queue is empty.

## Autoloads

Four autoloads, and no more:

| Name | Class | Holds |
| --- | --- | --- |
| `Settings` | `SettingsStore` | Settings in `user://settings.cfg` (defaults in `data/settings/default_settings.tres`) and key bindings |
| `Strings` | `StringTable` | Count lines and number formats over the string table |
| `Saves` | (none) | The run save and profile `SaveService`s |
| `Audio` | `AudioMixer` | Buses, volumes and the four audio players |

None holds run state; the run lives in `RunController`. The Godot AI add-on's `_mcp_game_helper` is a development autoload that the export filter excludes.

## Screens and the table

`ui/main.tscn` runs `App` (`ui/app.gd`), which owns the `RunController`, the `HandModel` and a `SceneSwitcher` (`game/scenes/`). The switcher shows one screen at a time with a back stack; screens are named by `ScreenId` constants and mapped to scenes in `App.SCREENS`. Each screen is its own scene in `ui/screens/` and receives the app in `open()`. The run lives beside the switcher, so changing screens keeps it.

New Run starts the full run; launched with `-- --demo`, the app plays the one-Year demo (`data/run/demo.tres`). The pause menu (`PauseMenu`) and notices (`SessionNotice`, `BooksNotice`) are sheets on canvas layers of their own.

**Building blocks.** `CommonsTheme` (`ui/theme/`) builds the one theme from `UiStyle` tokens (`data/ui/ui_style.tres`); screens style nothing by hand. `ScreenKit` composes simple pages. Painted rooms use `ui/room/` (`PropButton`, `RoomBox`, `RoomGlow`, `RoomLeaving`) and the `RoomParts` sprites (`data/ui/room_parts.tres`). `UiMotion` (`ui/motion/`) is the interface's motion, with every duration in `MotionPresets` (`data/ui/motion_presets.tres`). See [UI_LANGUAGE.md](UI_LANGUAGE.md) for the look.

`TitleScreen` places its controls on the poster from `TitlePage` (`data/ui/title_page.tres`, [ADR 0045](adr/0045-the-title-is-its-poster.md)). `CreditsScreen` reads `data/credits/credits.json`, which `tools/write_credits.py` writes from `LICENSE`, the asset manifests and [DEPENDENCIES.md](DEPENDENCIES.md).

### The table

The table is `ui/table2d/table_screen.tscn` (`TableScreen`): the brigade office's desk seen from above, with a poster under glass ([ADR 0046](adr/0046-the-table-is-a-desk-under-glass.md)). `TableDesk` lays it out from `DeskTop` (`data/ui/desk_top.tres`).

| Class | Job |
| --- | --- |
| `EventPlayer` | Plays the run's events a step apart so each play can be seen; moments hold its queue while they act |
| `TableCommands`, `TableInput` | What the player sends from the table, by mouse, keys or gamepad |
| `TableMoments`, `Callout`, `ResultBanner` | Acting out calls, bombs, a Set's end and the round's result |
| `ScoreSequence`, `ScoreBeats` | Acting out a `PLAY_SCORED` event from its score steps |
| `HandView`, `TrickPile`, `CardPool` | The hand's fan, the pile in the middle, and pooled card views so nothing is instanced mid-round |
| `SeatPanel`, `TableSeatRow`, `HouseholdMarks` | The villagers' seat cards and their state marks |
| `TableHud`, `Ledger`, `ActionBar` | The rack of meters and Quota, the score ledger and the controls |
| `DebuffStrip`, `CheatSheet` | The rules slip and the Rules booklet |
| `NeedPanel`, `AuditSlip`, `DiceBowl` | Declaring need and the audit |
| `PlotSwapSheet` (`ui/screens/`) | The plot swap, a sheet over the table |
| `TableSpeech`, `SpeechConditions` | Villager speech from events and the household's state |
| `TableColumns`, `TableResize` | Fitting the side columns, and rebuilding the table after a text size change |

`TableScreen` only lays out and renders events and holds no state the run lacks. Opened mid-Set, it replays the Set's events with no motion, speech or sound.

### Corruption and dread at the table

The dread layers show the run's state on the board without touching anything the player must read.

- `data/horror/horror_config.tres` lists `HorrorLayer`s. Each maps one input (a meter, the landlord seat, the corruption stage) through a curve to a weight, and names the shader parameters, textures, dressing and audio stems it moves.
- `BoardState` (`game/horror/`) turns meters, class and corruption into target weights and eases toward them; `DreadLayers` writes them into the post-process (`PostProcess`, `shaders/post_process.gdshader`) and other materials each frame, scaled by the `horror_intensity` setting.
- `ArtStages` resolves every staged asset to its `ArtVariant` for the current corruption stage; `ArtCache` holds the larger pictures. Code-drawn surfaces are worn by `BowlGrime` and get worse with the stage.
- `ReadingLight` keeps the papers the player reads above a contrast floor whatever the board does ([ADR 0035](adr/0035-accessibility.md)).

## The store room

Both shop pages are one painted room ([ADR 0044](adr/0044-the-store-is-a-room.md)); `StoreScreen` is both, and `black_market_screen.tscn` sets its `market` flag. `RoomBackdrop` draws the painting and reports where the counter and doorway lie; `RoomColumn` lays the header, shelf, Cadre cards and counter against those lines, from `StoreRoom` (`data/ui/store_room.tres`).

Each piece of the page is a stall set up with a `StallContext` (`CadreCounter`, `DirectiveRow`, `MarketGoods`, `CampaignStall`, `ReformStall`, `EnvelopeStall`, `SellDesk`, `DeskStall`, `DeckGoods`); stalls read their counter through `ShopDesk` and send commands through the controller. One `DetailSlip` explains whatever is hovered or focused. Envelopes open in `EnvelopeOverlay`, and `DeckSheet` picks deck cards.

**Invariant.** The shops never scroll; at larger text sizes their pieces fit down instead (see Text).

## The tutorial

The arrival is a third kind of run, `RunIdentity.Kind.TUTORIAL`, started with no save service and no profile, so it writes neither ([ADR 0026](adr/0026-tutorial.md)).

- **Authored play.** `data/run/tutorial/arrival.tres` (`TutorialScript`) holds the seed, each round's cards in deal order, the villagers' moves and claims, the dice and the steps. `RunTutorial` deals from it and gives each villager a `ScriptedVillager`, which `Bot` answers from first.
- **Steps.** `TutorialDirector` (`game/run/`) walks the steps. Screens call `app.arrival.attempt(...)` before acting; with no arrival running every action is allowed. `TableTutorial` and `StoreTutorial` connect the table and the shops.
- **On screen.** `TutorialLayer` (`ui/tutorial/`) draws the guide's slip (`TutorialSlip`), the light on the target and Skip. `Arrival` offers the tutorial on first launch; finishing or skipping writes the profile's first save (`ProfileSeen`).
- **Before the table.** The content note, the name page and the Arrival page (`ContentNoteScreen`, `SurnameScreen`, `ArrivalScreen`) each build the same desk, `ArrivalDesk` (`ui/arrival/`): the table's backdrop, poster and glass with the household register (`RegisterBook`), the tray of name seals (`SealTray`, `NameSeal`), the lot cup, the stamp, which is carried to the name's line on Confirm (`StampCarry`), and the content note folded under the paperweight (`NoticeSheet`) ([ADR 0051](adr/0051-the-arrival-begins-at-the-register.md)). Where things lie is `RegisterLayout` (`data/ui/register_layout.tres`). The pages replace each other with `App.show_in_place`, which plays no wipe. Skip on the Arrival page stands where it stands at the table during the arrival (`RackLine.arrival_skip`).

The arrival shows nothing of the dread board or corruption.

## Audio

`AudioEvents` (`game/audio/`) names a sound for every domain event; the table's `TableSounds` plays the events it shows through `Audio.play()`.

| Player | Data | Job |
| --- | --- | --- |
| `SfxPlayer` (`Audio.effects`) | `SfxBank` (`data/audio/sfx_bank.tres`) | Sound effects on the Effects bus, round-robin takes and a pitch spread |
| `AmbiencePlayer` (`Audio.ambience`) | `AmbienceScore` (`data/audio/ambience_score.tres`) | Looping beds that the dread layers bring in |
| `MusicPlayer` (`Audio.music`) | `MusicScore` (`data/audio/music_score.tres`) | One `MusicCue` at a time, its stems in sync, changing on a bar line |
| `VoicePlayer` (`Audio.voice`) | `VoiceTiming`, banks in `audio/voices/` | Villager babble: one letter sound per character |

- Every `BaseButton` gets its click from the `Audio` autoload as it enters the tree, so screens carry no sound code. Motion primitives call `Audio.fill`, which plays only into a silence, so a moment never sounds twice.
- `VoiceScript` is pure: it turns a line, its mood and a voice into a `VoicePlan` of letter sounds and reveal times, from a hash of the words, so a line always sounds the same.
- Files are in `audio/sfx/`, synthesis patches in `audio/patches/`, and every file's source and licence in `audio/sources/manifest.csv`, which a test enforces. Sound choices are in `audio/sources/SOUND_STYLE.md`, the music plan in `audio/music/CUES.md`.

## Text

- **The string table.** Every player-facing string lives in `data/strings/strings.csv`, one English column, referenced by key ([ADR 0006](adr/0006-string-table.md)). Code passes keys to `tr()` or the `Strings` autoload. Ending text and the name lists are generated from their decision records, and tests compare the two; `tools/make_families.py` writes the families' strings.
- **Text size.** The `text_size` setting picks Standard, Large or Largest ([ADR 0034](adr/0034-text-size.md)). `TextSize` (`ui/theme/`) is the one source of font sizes: `TextSize.px(base)` scales a size, `TextSize.fit` fits text to a fixed box but never below Standard, and display type keeps its size. A change rebuilds the theme and the screen; the table rebuilds at the next deal.
- **Keywords and tips.** `Keywords` (`ui/screens/`) marks game terms in rules text as links; `KeywordTips` shows their slips. Every slip and tooltip is placed by `SlipPlacer`.

**Invariants.** No literal player-facing string in code. Every font size in `ui/` goes through `TextSize`; art that holds a letter keeps its size. When a screen is full, it makes room in the order ADR 0034 gives: display type holds, margins and gaps give way, print fits, prose scrolls (`ProseScroll`).

## Accessibility

[ADR 0035](adr/0035-accessibility.md) covers this section.

- **Keys.** `KeyBindings` (`game/input/`) owns the keyboard keys of the `commons_*` actions, saved with the settings; `ControlsPage` (`ui/screens/`) rebinds them. Gamepad buttons are fixed. `InputDevice` tracks whether keys, a pad or the mouse is in use.
- **Motion and flashes.** `reduced_motion` shortens or skips all motion at once, including shakes; `no_flash` stops every flicker.
- **Colour.** States that colour shows also have a shape or words, such as `HintTick` on a hinted card.
- **The window.** `DisplayWindow` (`ui/`) applies the window settings on a real launch only; a change stands only once the player keeps it.
- **Checks.** The playtest walk takes `--grayscale`, `--reduced-motion` and `--text-size N` (`tools/display_flags.gd`); `ClipCheck` (`tests/support/`) finds clipped text on every screen at every size.

The minimum hardware is in [ADR 0036](adr/0036-minimum-spec.md) and measured in [perf.md](perf.md).

## Tests

`bash tools/test.sh` runs every gdUnit4 suite headless ([ADR 0003](adr/0003-test-framework.md)), with a time limit and an output cap, and fails on any file-detector mismatch line. Suites are:

| Folder | Holds |
| --- | --- |
| `tests/unit/` | One class or rule at a time, including the layer and text scans |
| `tests/integration/` | Screens, the controller, saves and layouts at both window sizes and every text size |
| `tests/golden/` | Determinism: seeded rounds, runs and scores compared against `.golden` files |
| `tests/support/` | Shared helpers: scripted runs and rounds, `ClipCheck`, `SourceScan`, `TestFolder` |
| `tests/fixtures/` | Inputs for the checks, such as scripts that must fail them |

The playtest walks (`tools/playtest.gd`) play the game through its real UI and carry their own assertions; `.github/workflows/playtest.yml` runs them (see [DEVELOPMENT.md](DEVELOPMENT.md)). The Python tools are tested with `python -m pytest -q tools`. CI (`.github/workflows/ci.yml`) runs lint, tests, a short tournament and an export; `nightly.yml` adds a long tournament, the balance harness and the soak ([ADR 0005](adr/0005-ci-and-release-hosting.md)).

## Tools

A tool run with `--script` reads options through `ToolOptions`, writes reports through `ToolFiles` and exits 0, 1 on a fault or 2 on bad options. Commands are in [DEVELOPMENT.md](DEVELOPMENT.md).

| Tool | Main classes | Job |
| --- | --- | --- |
| `tournament.gd` | `TournamentRun`, `TournamentLog` | Seeded bot games between tiers, every seat deciding through `PlayRanker` ([TOURNAMENT_LOG.md](TOURNAMENT_LOG.md), [ADR 0010](adr/0010-measuring-tiers.md)) |
| `ladder_report.gd` | | Debuff ladder tier shares |
| `balance.gd` | `BalanceDriver`, `BalanceStrategy`, `BalanceReport` | Full runs with collective, private and mixed strategies ([ADR 0027](adr/0027-balance-harness.md)) |
| `soak.gd` | `SoakDriver`, `SoakLog`, `SoakFaults` | Full runs saved and resumed at every Set's end ([ADR 0037](adr/0037-stability.md)) |
| `perf_budget.gd` | `PerfCore`, `PerfSaves`, `PerfWindow`, `PerfLimits` | The performance budget, with two rows for a villager's decision through the native ranking ([ADR 0036](adr/0036-minimum-spec.md), [perf.md](perf.md)) |
| `search_strength.gd`, `search_styles.gd`, `search_fixtures.gd`, `native_search_bench.gd` | `SearchStrengthMatch`, `SearchStyle`, `SearchPositions` | Measure the native search: an Expert against another tier, each villager style and family against Hard, the recorded rollouts the library is tested on, and the library against `SearchReference` ([native/README.md](../native/README.md)) |
| `playtest.gd` | `WalkBase`, `WalkProfile` | Plays the demo or the tutorial through the real UI |
| `demo_screenshots.gd`, `board_states.gd` | `DisplayFlags` | Renders screens and board states |
| `art_cleanup.py`, `pack_atlas.py`, `normal_map.py`, `make_sfx.py`, `make_ambience.py`, `make_families.py`, `tools/voice_proto/render_bank.py` | | Asset and data generation, deterministic |

- `WorkerPool` runs the harnesses' worker threads, the first task alone first, and serves their rankings through `NativeRelay` on the calling thread; `BalanceErrors` fails a run on any logged engine error.
- `WalkBase.member`, `invoke` and `assign` are the only way a tool reaches a private member of the game; a missing name fails the walk with a `MISS` line. Grep the walks before renaming a control they use.
