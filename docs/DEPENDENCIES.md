# Dependencies

| Name | Version | License | Why | Replaced |
| --- | --- | --- | --- | --- |
| [Godot AI](https://github.com/hi-godot/godot-ai) (`addons/godot_ai`) | 4.3.1 (`35da2c2`) | MIT | Lets an AI coding agent drive the Godot editor; development only | Coding-Solo/godot-mcp, no commits since 2026-04-16 |
| [gdUnit4](https://github.com/godot-gdunit-labs/gdUnit4) (`addons/gdUnit4`) | v6.2.2 (`0127a55`) | MIT | Test framework; development only | Hand-written runner |
| [gdtoolkit](https://github.com/Scony/godot-gdscript-toolkit) | 4.5.0 | MIT | Lint and format; development only | Nothing |
| [godot-rust (gdext)](https://github.com/godot-rust/gdext) (crates `godot`, `godot-core`, `godot-ffi`, `godot-cell`) | 0.5.6, unmodified, pinned in `native/search_gd/Cargo.toml` and `native/Cargo.lock` | MPL-2.0 | Binds the native search to the engine; linked into the native search library, which ships | Nothing |
| [glam](https://github.com/bitshifter/glam-rs) | 0.32.1, unmodified, pinned in `native/Cargo.lock` | MIT OR Apache-2.0 | Vector types gdext uses; linked into the native search library, which ships | Nothing |
| [libc](https://github.com/rust-lang/libc) | 0.2.191, unmodified, pinned in `native/Cargo.lock` | MIT OR Apache-2.0 | C types gdext uses on Linux; linked into the Linux native search library, which ships | Nothing |
| [Rust standard library](https://github.com/rust-lang/rust) | 1.100.1, the toolchain CI builds with | MIT OR Apache-2.0 | Linked into the native search library, which ships | Nothing |
| [cargo-zigbuild](https://github.com/rust-cross/cargo-zigbuild) | 0.25.0, pinned in `.github/actions/build-native` | MIT | Links the shipped Linux native search library against glibc 2.28 in CI; not shipped | Building in an older container |
| [Zig](https://ziglang.org) (the `ziglang` package) | 0.17.1, pinned in `.github/actions/build-native` | MIT | The linker cargo-zigbuild runs; routines of its compiler runtime may be linked into the Linux native search library, which ships | Nothing |
| [Pillow](https://github.com/python-pillow/Pillow) | 12.0.0 | MIT-CMU | Image work in the art cleanup script; development only | Nothing |
| [pytest](https://github.com/pytest-dev/pytest) | 8.4.1 | MIT | Tests for the Python tools in `tools/`; development only | Nothing |
| [Ruff](https://github.com/astral-sh/ruff) | 0.12.9 | MIT | Lint and format for the Python tools, configured in `ruff.toml`; development only | Nothing |
| [fontTools](https://github.com/fonttools/fonttools) | 4.63.0 | MIT | Cuts the Chinese face in `tools/subset_hanzi_font.py`; development only | Nothing |
| [Oswald](https://github.com/googlefonts/OswaldFont) (`art/fonts/Oswald-Variable.ttf`) | google/fonts `ofl/oswald`, fetched 2026-11-03, SHA-256 in the font note below | SIL OFL 1.1 (`art/fonts/Oswald-OFL.txt`) | Condensed poster face for all UI text, titles and card ranks; ships | Godot's default font |
| [Courier Prime](https://github.com/quoteunquoteapps/CourierPrime) (`art/fonts/CourierPrime-*.ttf`) | google/fonts `ofl/courierprime`, fetched 2026-11-03 | SIL OFL 1.1 (`art/fonts/CourierPrime-OFL.txt`) | Typewriter face for the work-point ledger; ships | Godot's default font |
| [Noto Serif SC](https://github.com/notofonts/noto-cjk) (`art/fonts/NotoSerifSC-Black-subset.ttf`) | google/fonts `ofl/notoserifsc`, the variable font fetched 2026-11-24 and cut by `tools/subset_hanzi_font.py` to weight 900 and the 17 characters the data holds | SIL OFL 1.1 (`art/fonts/NotoSerifSC-OFL.txt`); no Reserved Font Name | Decorative Chinese face for seals: the Struggled ending's 斗地主 and the families' hanzi (ADR 0024); ships | Leaving the seal out (the full font is 25 MB) |
| Godot Engine | 4.7.2-stable | MIT, plus bundled third-party licenses | The engine; ships in every build, and its notices ship as `THIRD-PARTY-NOTICES.txt` | Nothing |
| [godot-ci image](https://github.com/abarichello/godot-ci) | 4.7.2, digest pinned | MIT for the image's own files; the packages it bundles keep their licences | CI environment; not shipped | Nothing |
| [appimagetool](https://github.com/AppImage/appimagetool) | 1.9.1, SHA-256 pinned | MIT | Builds the Linux AppImage in CI; not shipped | Nothing |
| [AppImage type2-runtime](https://github.com/AppImage/type2-runtime) | 20251108, SHA-256 pinned | MIT, with statically linked components under their own licences (listed in its LICENSE) | Ships inside the AppImage | Nothing |
| [butler](https://github.com/itchio/butler) | 15.32.0, SHA-256 pinned | MIT | Pushes builds to itch.io in CI; not shipped | Third-party GitHub action |
| [NSIS](https://nsis.sourceforge.io/) | Ubuntu package in CI | zlib/libpng; the LZMA module the installer uses is CPL 1.0 | Builds the Windows installer, which contains NSIS's installer code; the compiler is not shipped | Nothing |
| [game-sfx](https://github.com/GhazaGG/Game-Sound-Effect-for-Claude) (`tools/third_party/game_sfx`) | `0f287ed`, unmodified | MIT | Renders the sound patches in `audio/patches/` for `tools/make_sfx.py` and `tools/make_ambience.py`; development only | Nothing |

Godot AI is excluded from every export preset (`addons/godot_ai/*`). Update it with its dock's Update button, then update the version in this table.

The fonts are pinned by SHA-256. Re-download only from the google/fonts repository and update these hashes:

- `Oswald-Variable.ttf` 5b38c246e255a12f5712d640d56bcced0472466fc68983d2d0410ec0457c2817
- `CourierPrime-Regular.ttf` 72f793376f8e2841656bf21d77a5de010f2929bd6956a22ee848ad0c7eb978af
- `CourierPrime-Bold.ttf` ff1f38786c849d1c41fa8e447960abdb2bd75fdfb0cfcdeb524fad65a5af3638
- `NotoSerifSC[wght].ttf` (the source, not in the repository) 050080d9255a86808f2945bffac582b31ef32bc36411ce29563b4961670c66f9
- `NotoSerifSC-Black-subset.ttf` (what `python tools/subset_hanzi_font.py PATH/TO/NotoSerifSC[wght].ttf` writes from that source) b5ebb32ac762178b988fb115c67f6bba1ca5599994f5caa8898b91ba1ca9f0c9

The OFL requires the license to travel with the fonts, so every export preset includes `art/fonts/*.txt`.

The native search library ships beside the game's binary. `native/NOTICES.txt` holds the notices of what is linked into it, with the MIT and MPL-2.0 texts, and the release appends it to `THIRD-PARTY-NOTICES.txt`; update both with `native/Cargo.lock`. MPL-2.0 asks that the source of the files it covers be available: the gdext crates are used unmodified, so their source is the 0.5.6 release named in the table and in the notices.
