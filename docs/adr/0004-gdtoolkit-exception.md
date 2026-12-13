# ADR 0004: Keep gdtoolkit past the 12-month activity bar

- Status: Accepted (2026-10-30)

## Context

The project's rule for development tools is a release or commit in the last 12 months. gdtoolkit's latest release, 4.5.0 (2025-10-09), missed that bar by three weeks and predates Godot 4.7. It provides the GDScript linter and formatter the project uses (`gdlint`, `gdformat`), and it parsed the Godot 4.7 scripts it was tried on.

## Decision

Keep gdtoolkit 4.5.0 (MIT), pinned in `requirements-dev.txt`. It runs only in development and CI and never ships.

## Consequences

- New GDScript syntax may fail to parse. If that happens, move to GDQuest's GDScript-formatter (MIT, actively released) and record it in a new ADR.
- Re-check for a gdtoolkit release whenever Godot is upgraded.
