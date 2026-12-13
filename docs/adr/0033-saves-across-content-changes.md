# ADR 0033: A save from other content resumes at its Quota's start

- Status: Accepted (2026-11-17). Revised 2026-11-25: the stamp also covers the village and the bosses.

## Context

A run save is a checkpoint plus the commands since (`RunRecord`, described in [docs/ARCHITECTURE.md](../ARCHITECTURE.md)). The checkpoint is the whole run at the start of a Quota or at its end. Everything after it is rebuilt by replaying the commands: the deal, the debuff ladder and both shops' stock are drawn again from the run's streams.

A command names a slot, such as "buy the Cadre in slot 1", which is only true against the pools the command was made with. When a build adds content to a pool, or changes a number that sizes a shop or the ladder, a save made mid-Quota replays against a different shelf. It either buys something the player never chose, with no sign, or sends a command the run refuses, and Continue fails for good. The game is meant to grow by expansions, and each would do this to every mid-Quota save.

## Decision

- A save is stamped with the content it was written against: the game's version and a hash of everything a run draws by slot. That is every definition in the Cadre, Campaign, Directive, Reform and debuff pools with its plain values, the boss pool and every boss, the village book with every family and sent-down youth it seats (their personalities and trait shifts), and the numbers that size both shops, the ladder and the plot counter. `ContentStamp` (`game/run/content_stamp.gd`) makes it. The stamp is kept beside the save, under its seal, not inside the data.
- A save whose stamp is not this build's resumes at its checkpoint. The commands since, and the villagers' decisions written for them, are left out. The run stands at the start of its Quota, or where the Quota ended if the save was made in the shops. A save with no stamp is treated the same way.
- A save whose commands no longer apply also resumes at its checkpoint. This can happen between two builds of one version, when a rule changed and the data did not.

## Consequences

- The player loses at most the Quota in play, or one shop visit's purchases, and only on the first Continue after an update. Coupons spent in that visit come back with the checkpoint.
- The first Continue after any change to a pool or its numbers restarts the Quota in play, including every balance pass.
- `RunController.resume_saved` reads the stamp before it replays. `RunRecord.resume` still returns null on a command that does not apply.
- `tests/integration/test_content_stamp.gd` covers a save of this build, one of another, one with no stamp, a round in play, a command that no longer applies, and what the stamp reads.
- Content is added and tuned, never removed or renamed. A checkpoint names what the household holds by ID, so a removal needs a migration of its own.
- The checkpoint's own fields are covered by the schema version and migrations. A player who edits the stamp gets a restart of the Quota; the seal answers edits to a save ([ADR 0022](0022-the-file-and-unofficial-builds.md)).
- Rejected: saving every shelf's stock in the checkpoint (it fixes the shops but not the ladder or tuned numbers, and needs a schema change for each new shelf), a version number alone (builds between releases share one), and refusing the save (a run of hours is worth more than a Quota).
