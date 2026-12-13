# ADR 0028: Names and generations

- Status: Accepted (2026-11-15)

## Context

People in a run need names, the player's family persists across runs as generations, and the game touches real history, so some names must never appear. This record fixes how names are drawn, which names are refused, how a family changes between generations, and how the player chooses a surname on first launch.

## Decision

### Naming

- A person has a given name and a surname, written in pinyin without tone marks ("Jianguo Wang"). At the table, in the epilogue and in the history a villager is called by surname alone. The full name appears where a person is introduced: the dossier, the Quota page, the run setup page and the ending page.
- Given names are drawn when a run starts, on a stream of their own (`names`), so naming moves no deal, bid or event. The player and every family in the roster get one, and a sent-down youth gets one on arrival. No two people in a run share a full name or a given name.
- Names are stored in the run save. The profile stores only the surname the player chose.
- Nothing in the game states or implies a gender, and a name is never tied to a portrait.

### Era pools

The pool depends on the generation, which rises by one with every run the family starts. Only the names change with the generation; the village, the Quotas and the table do not.

| Generation | Pool | Names |
| --- | --- | --- |
| 1 | Old | Before 1949: luck, wealth, flowers, rustic names |
| 2 | Founding | The 1950s: building the country, peace, victory |
| 3 | Red | The 1960s and 1970s |
| 4 and later | Reform | The 1980s and 1990s, one-syllable and doubled names |

The pools, the blocklists and the offered surnames are data in `data/villagers/names.tres`, a `NameBook` (`data/villagers/name_book.gd`) of `NamePool` resources. `NameBook.pool_index` picks the pool for a generation. `core/run/run_names.gd` draws the names.

### Names never produced

The `NameBook` holds two blocklists:

- Given names blocked with every surname: leaders, officials and public figures whose given name alone points to one person, plus the two Xiaogang farmers the game's history note names. A test checks that no pool name is on this list.
- Full names blocked as a pair (surname and given name): public figures with short or common given names, and every pairing of a pool name with a surname the game uses that matches a well-known person.

A draw takes a name from the pool that nobody in the run holds and that neither list blocks with the person's surname. If a pool has none left, the draw moves to the next pool, and the last pool moves to the first. The lists cannot be complete, because common surnames and short given names will always match someone. They are data, so a reported name is one line to add.

### From one generation to the next

- A family keeps its surname, its place in the village, its memory of the player's family and its bot tier.
- Its five personality traits (bomb aggression, cooperation, honesty, ambition, grudge) can drift. Each generation from the second, each trait moves one level up or down with equal chance, with the drift probability set in `data/villagers/village.tres`, and stays within low, mid and high. The drift is slow, so a family stays recognisable for several generations.
- A family's voice pitch also drifts by up to `pitch_step` each generation, never more than `pitch_limit` in all (`data/villagers/village_book.gd`). The shift is applied when a line plays, never to the rendered voice bank.
- `VillageDrift` (`core/run/village_drift.gd`) keeps the drift in the profile as an offset per family and trait. It draws on a stream seeded by the generation number, so the same profile always gives the same village. Every village family is drawn for, in book order, whether or not the profile has unlocked it, so unlocking a family never changes another family's drift.
- The drift is copied into the run when it starts, so a saved run keeps the village it began with. The first generation is the village as defined.
- Sent-down youth have no generations: each is new.

### The surname step

On first launch, after the content note and before the Arrival page, one page asks for the family's name:

- A text field takes 1 to 12 Latin letters (first capitalised, the rest lowered; no spaces, digits or marks). A row of 24 common surnames offers shortcuts, and a Random button picks one. The 24 are in `offered_surnames`, and none is a roster family's surname.
- A surname held by a village family is refused ("The {name} family already lives here."). A sent-down youth who would share the player's surname is given another.
- The field opens focused with a default filled in, so one Confirm is enough.
- The surname is held until the tutorial ends or is skipped, and is written with the profile's first save ([ADR 0026](0026-tutorial.md)). Settings shows it and can change it between runs; while a run is saved or the arrival is playing it says so instead.
- The player's given name is drawn each run like everyone else's.

## Consequences

- The profile carries the per-family drift and the surname, and the run save carries the given names and the drift. Both have migrations for older saves.
- A run started without a profile (the balance harness, tests) uses the `fallback_surname` ("Zhang"), the first pool and no drift. No sent-down youth is named Zhang, so event draws are unaffected.
- A player whose surname is one the youth use never meets a youth of that name.
- A test simulates 10,000 runs across generations 1 to 6 and finds no duplicate name in a run and no blocked name, including with every listed surname as the player's.
- Rejected: a fifth pool for names that became fashionable after 2000. The Reform pool stays in use from generation 4 on.
