# ADR 0021: The first content set, growth and pushback

- Status: Accepted (2026-11-14). Every number lives in data and is tuned there. Names are working names.

## Context

The design gave the first Cadres one line each, sketched two Campaigns and three Reforms, and named no Directive. The content had to serve these goals:

- Commons is a roguelike deckbuilder first, not a Fight the Landlord simulator. There must be enough content to build a strategy that hangs together.
- Only the player builds. The game and the villagers put obstacles in the way, or score without a plan.
- Power grows during a run and a little between runs, as stronger things unlock.
- When the player grows stronger, the game grows harder because of it. That is the political message, and it stays underneath the play.

Base targets grow about 27 times from Year 1 to Year 8 for the same kind of Quota, so a build has to scale.

## Decision

### Pushback: overfulfilment

Beating a Quota by a full step (`over_step_percent` in `data/run/default_sets.tres`) is rewarded and punished at once. Each step, up to `over_max_steps` a Quota:

- pays extra coupons (`over_bonus_coupons`);
- raises every later Quota's target by `norm_percent_per_step`, for the rest of the run;
- adds Resentment (`overfulfilment` in `data/run/resentment.tres`).

This is the ratchet effect of planned economies: next targets are set partly from the last result, which gives managers a reason to hide what they can do. A Quota ends with the round that reaches its target, so a player near the target can hold back. `QuotaClose` applies it. The other answers to a strong player (debuff ladders, bosses, Resentment turning the villagers on a landlord, Famine and Denunciation) are unchanged.

### Audits are dice

An audit is a die the player can see: one die per villager who declared, thrown into a bowl, each in that seat's colour. A roll within the audit faces means that villager is audited. `NeedAudit.faces` counts the faces: `base_faces`, plus `informer_faces` with an informer in the village, plus modifiers, capped at `max_faces` so a check is never certain (`data/run/audit.tres`). The shown chance and the die always agree, because the die is the rule.

### What the player collects

| Kind | Holds | Lasts | Source |
| --- | --- | --- | --- |
| Cadre | `cadre_slots` | The run | State store (collective) and black market (private) |
| Campaign | `campaign_slots` | One use | Either shop, and envelopes |
| Directive | Used at once | The run | State store, envelopes |
| Reform | No limit | The run | State store, one offered per visit |
| Plot card | The plot's room | The run | Black market |
| Mark on a card | On the card | The run | Campaigns, marked plot cards from parcels |

Capacities and prices are in `data/run/default_shop.tres` and `data/run/black_market.tres` (`ShopParams`). Every black-market purchase adds Resentment.

- **Cadres** are collective (apply to everyone at the table) or private (apply to the player who holds them). Hand types still form by printed rank under every rank Cadre; only what beats what changes.
- **Campaigns** are one-use. A Campaign is used on the player's turn or at the moment its text names. A peasant has no turn before the landlord's first play, so when one holds Mutual Aid or Appeal the round pauses once before that play.
- **Directives** each raise a family of hand types by one level, and together cover all 14 types.
- **Reforms** change the rules of the run: more room, cheaper failure, more coupons, no shuffle between rounds. The pool is `data/run/reform_pool.tres`.
- **Marks** are saved per deck card ([ADR 0041](0041-marks-on-deck-cards.md)): an owner's stamp, and Model, which doubles the card's Grain for whoever scores it. A Model card is in the shared deck, so an opponent can be dealt it.
- **Envelopes** are packs: opening one shows several items and the player keeps one. Definitions are in `data/modifiers/envelopes/`.

The content itself is data: Cadres in `data/modifiers/*.tres` (pool: `data/run/cadre_pool.tres`), Campaigns in `data/modifiers/campaigns/`, Directives in `data/modifiers/directives/`, Reforms in `data/modifiers/reforms/`. Directive names use Great Leap farming terms and are names only, with no quoted slogan.

### Unlocks between runs

Every item has an `unlock_tier` in its data (`ModifierDef.unlock_tier`). Tier N opens after N finished runs, won or lost. Strong scaling pieces sit in later tiers, so a veteran's runs can reach further than a first run, by a little. The tiers are listed by reading the data, not here.

## Consequences

- `RunState` carries the norm steps, marks per deck card, hand levels, per-Cadre state, Reforms held, and the last round's play order.
- The bots do not use Campaigns. They stay legal when Seizure Notice, Anonymous Letter, Mutual Aid, Appeal or a 4-card Straight happens to them.
- Every item has a golden test and its string keys.
- Later content: the second wave ([ADR 0032](0032-second-content-wave.md)), wild ranks ([ADR 0029](0029-wild-ranks.md), needed by Model Worker, Mass Line and Industrialization) and the households and card designs of [ADR 0025](0025-meta-progression.md).
- Rejected: whole-hand swaps (a landlord holds 20 cards against 17, so only Mutual Aid's small trade keeps hand sizes).
- Rejected: a hidden 15% audit roll, which the player could not read.
