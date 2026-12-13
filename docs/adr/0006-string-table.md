# ADR 0006: String table as a Godot CSV translation

- Status: Accepted (2026-10-31)

## Context

Display text must sit behind string keys in one English table. The format was not specified.

## Decision

- `data/strings/strings.csv` has one `en` column. Godot's CSV translation importer turns it into `data/strings/strings.en.translation`, which `project.godot` registers under `locale/translations`. Presentation code reads it with `tr()`.
- `core/` holds keys only and never calls `tr()`.

## Consequences

- The compiled `.translation` file is committed through Git LFS, so a fresh clone does not report a missing resource before its first import. Re-import after editing the CSV.
- The game is English only, so the CSV keeps one language column.
- Rejected: a typed Resource holding a dictionary, which needs no import step but custom code for what the engine already does.
