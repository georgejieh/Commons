# Commons

A single-player roguelike deckbuilder built on the card game Fight the Landlord (斗地主).

You head a household in a village brigade. Each round is a hand of Fight the Landlord against two villagers, and what you bank counts toward a grain Quota that rises through the Year. Between Quotas you spend ration coupons in the state store and the black market on Cadres, Campaigns and changes to your deck. Missing a Quota raises Famine, and dealing in private raises Denunciation. A full run is eight Years, and the demo is one.

The game is in development. Releases are early builds.

## Download and play

1. Open the [latest release](https://github.com/georgejieh/Commons/releases/latest).
2. Download the file for your system: the Windows setup or the Linux AppImage.
3. Open it and play. The release page explains the warning unsigned builds show on first launch, and the extra step Linux needs.

Commons runs on 64-bit Windows and Linux. There is no macOS build.

Saves live in your user data folder, so installing a new version never touches them.

## Building from source

You need [Godot 4.7.2](https://github.com/godotengine/godot/releases/tag/4.7.2-stable), [Git LFS](https://git-lfs.com/) and [Rust](https://rustup.rs/) 1.100.1.

```bash
git lfs install
git clone https://github.com/georgejieh/Commons.git
cd Commons
bash tools/build_native.sh
godot --headless --path . --import
```

Then open the folder in Godot and run the project. [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) has the commands for tests, lint, exports and the headless tools.

## Repository layout

| Folder | Holds |
| --- | --- |
| `core/` | Game logic with no engine nodes or I/O: cards, rules, scoring, modifiers, bots and the run loop |
| `data/` | Content and tuning as Godot Resources, and the string table |
| `game/` | Controllers, saves, audio and autoloads that connect `core/` to the screens |
| `ui/` | Screens, the table, the store room and the tutorial |
| `art/`, `audio/`, `shaders/` | Assets, with a manifest of where each came from |
| `tests/` | Unit, integration and golden tests (gdUnit4) |
| `tools/` | Headless harnesses, the UI playtest walk and asset scripts |
| `docs/` | Architecture, the code standard, decision records and dependencies |
| `native/` | The villagers' search in Rust, and its bridge to the engine |
| `addons/` | Third-party editor add-ons used in development; none ship in a build |

Dependencies run one way: `ui` → `game` → `core`. Start with [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), then [docs/CODE_STANDARD.md](docs/CODE_STANDARD.md). Decisions and their reasons are in [docs/adr/](docs/adr/).

## How it is made

Commons is made with AI tools, directed and playtested by its author. The code, tests and documents are written with AI coding agents, the pictures are generated, and the sounds are synthesised or taken from the sources named in the game's credits, under the licences recorded there. `art/sources/manifest.csv` and `audio/sources/manifest.csv` record where every asset came from.

## License

Proprietary. See [LICENSE](LICENSE). Third-party components are listed in [docs/DEPENDENCIES.md](docs/DEPENDENCIES.md).
