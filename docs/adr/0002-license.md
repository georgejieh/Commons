# ADR 0002: Proprietary license

- Status: Accepted (2026-10-30)

## Context

Commons is a free game with a donation button. The repository is public because CI and releases run on GitHub. The code, art and design should not be reusable as a paid clone.

## Decision

The repository is proprietary: all rights reserved, and released builds are free to download and play. `LICENSE` states the terms.

## Consequences

- The source is visible but not open source.
- Shipped add-ons must be permissively licensed (MIT, Apache-2.0, BSD, CC0). No GPL code ships.
- A donation button can count as earning money, so no non-commercial (NC) licensed assets are used.
- Rejected: MIT, which lets anyone reuse and sell the code, and GPL-3.0, which allows reuse and requires derivatives to stay GPL.
