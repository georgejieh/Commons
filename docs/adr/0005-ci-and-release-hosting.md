# ADR 0005: Public GitHub repository for CI and releases

- Status: Accepted (2026-10-30)

## Context

The project needs CI, enforced merge blocking and release hosting. A private repository on GitHub Free cannot enforce merge rules. A private repository on GitHub Pro can, but has limited Actions minutes, which macOS runners use up faster.

## Decision

- A public repository, `georgejieh/Commons`, with default branch `main`. The source stays proprietary ([ADR 0002](0002-license.md)).
- A ruleset with no bypass requires pull requests and passing `lint`, `test` and `export` checks, so nothing is pushed straight to `main`.
- CI pins the `barichello/godot-ci` image by digest, actions by commit, and downloaded tools and the AppImage runtime by SHA-256.
- Releases run the full CI first and publish only from `vX.Y.Z` tags on `main`.

## Consequences

- Merge rules work on any plan and Actions minutes are free, including macOS runners.
- Nothing with a redistribution limit goes in the repository, including raw or derived Sonniss sounds.
- Ubuntu packages and hosted runner images still change, so builds are close to repeatable, not identical.
