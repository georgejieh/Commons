"""Cuts a painted page and its parts out of the painted concept sheets (ADR 0044).

The parts are painted on sheets of one flat key colour, each sheet twice: as it looks at
corruption stage 0, and decayed. A data file says where each part lies, how large the game
draws it and what is done to it, which painting becomes which backdrop, and what the
parts' files are named after (`prefix`): `tools/store_parts.json` for the state store,
`tools/title_parts.json` for the title.

For each part:

1. Cut its box from both versions of its sheet.
2. Key the sheet's colour out by how magenta a pixel is, since the painted key is never
   exact, with the key's share taken back out of every edge pixel, so no pink fringe is
   left. Only pixels within reach of the key are touched, so a faded rose stays.
3. Copy or calm a patch, or several, where the part says so: a nine-slice middle that must
   not hold a clip (a copy may `feather` its edge in by that many pixels, so a repair among
   stains has no seam), or a ground a price is printed on, which stays quiet however worn
   the part is. A part with lenses (`glass`: a list of `{"centre": [x, y], "radii": [rx, ry]}`
   in sheet pixels) has everything inside each lens made clear glass, a faint warm tint with
   a little more alpha where the painting has a highlight or a crack, since the key colour
   shows through painted glass and no colour of the painting is kept there.
4. Warm what the key has bled into the dark of a part, unless the part is meant to hold a
   rose (`rose`): where red and blue run together over green, and where a dark maroon has
   blue beside its green, both come down to what the browns round it have. A thing of wire
   (`iron`) has its ink brought to near black too.
5. Trim both versions to the one box that holds either, so a part keeps its place, and its
   nine-slice margins, from stage to stage, with CLEAR pixels of clear edge.
6. Scale to the size it is drawn at, and save.

A thing that is part of a page's painting, as the title's cloth is, has its other states
and its lettering cut from edits of that painting (`paintings` in the data): see
`tools/painted_states.py`.

A page's backdrops are cut from paintings by `rooms`: one crop of each painting, or a list
of entries, each with its `crop` and its `from` (target file: painting), so a page can keep
only what shows. An entry may carry `tone`, a glare brought down before it is cropped:
`box` (where the whole of it applies, in the painting's pixels), `feather` (how far it
fades out past the box), `knee` (the luma up to which wood is left as it is) and `amount`
(the share of the excess over the knee taken off, the hue of what is taken off going over
to the wood's own). A side of the box on the painting's edge does not fade.

The output is deterministic: the same sheets always give byte-identical files.

    python tools/cut_store_parts.py SHEETS_DIR [--data tools/title_parts.json] [--root .]
"""

import argparse
import json
from pathlib import Path
from typing import Any

from PIL import Image, ImageChops, ImageFilter

from glass_and_glare import glass, toned
from painted_states import (  # noqa: F401, the tests reach them here
    inked,
    joined,
    kept,
    kept_clear,
    lightened,
    moved,
    outline_box,
    painted_over,
    painted_state,
    shaded,
    threaded,
)

DATA_PATH = Path(__file__).resolve().parent / "store_parts.json"
# What a part's file is named after, unless the data says otherwise.
PREFIX = "ui_store_"
# Clear pixels kept round a part.
CLEAR = 2
# A pixel this magenta (the lesser of red and blue, less green) or more is all key.
KEY_FULL = 190
# A pixel this magenta or less is all part.
KEY_NONE = 60
# How far from a pixel of key a pixel may lie and still hold some of it, in sheet pixels.
KEY_REACH = 3
# A pixel this magenta or more, with no rose meant, holds some of the key's bleed.
BLED = 3
# What blue comes down to where the key has bled, as a share of green, and how much of the
# red over green goes with it.
WARM_BLUE, WARM_RED = 0.9, 0.5
# A dark maroon: not brighter than this, and this many times as red as green. Past it is
# red paint, and short of it grey iron.
MAROON_LUMA = 135
MAROON = (1.25, 2.4)
# The blue and the red a brown of its green has at the most, as shares of green.
BROWN_BLUE, BROWN_RED = 0.62, 1.6
# Over how much more blue than a brown's, as a share of green, the whole of it is taken.
BROWN_FADE = 0.2
# A pixel no channel of which reaches this is ink, and ink is warm: this much redder than
# its green at the most, and this share as blue.
INK = 72
INK_RED, INK_BLUE = 12, 0.8
# An edge pixel is left no more magenta than this once the key is taken out of it.
SPILL_LEFT = 24
# A pixel fainter than this is dropped.
LEAST_ALPHA = 24
Box = tuple[int, int, int, int]
RGB = tuple[int, int, int]
RGBA = tuple[int, int, int, int]


def magenta(red: int, green: int, blue: int) -> int:
    """How much of the key a colour holds: the lesser of red and blue, less green."""
    return min(red, blue) - green


def key_out(sheet: Image.Image) -> Image.Image:
    """The sheet with its key clear and no key left in the edges of what is on it."""
    image = sheet.convert("RGB")
    red, green, blue = image.split()
    strength = ImageChops.subtract(ImageChops.darker(red, blue), green)
    key = middle_colour(image, strength.point(lambda value: 255 if value >= KEY_FULL else 0))
    seen = strength.point(lambda value: 255 if value > KEY_NONE else 0)
    reach = seen.filter(ImageFilter.MaxFilter(2 * KEY_REACH + 1)).load()
    result = image.convert("RGBA")
    pixels = result.load()
    width, height = result.size
    for y in range(height):
        for x in range(width):
            if reach[x, y]:
                pixels[x, y] = _unmixed(pixels[x, y][:3], key)
    return result


def middle_colour(image: Image.Image, mask: Image.Image) -> RGB:
    """The middle value of each channel over the pixels mask holds."""
    channels = []
    for channel in image.split():
        counts = channel.histogram(mask=mask)
        half, seen, middle = sum(counts) / 2, 0, 0
        for value, count in enumerate(counts):
            seen += count
            if seen >= half:
                middle = value
                break
        channels.append(middle)
    return channels[0], channels[1], channels[2]


def _unmixed(colour: RGB, key: RGB) -> RGBA:
    """A pixel near the key as what it is made of: the part's own colour, and how much."""
    held = (magenta(*colour) - KEY_NONE) / (KEY_FULL - KEY_NONE)
    alpha = 1.0 - min(max(held, 0.0), 1.0)
    if alpha * 255 < LEAST_ALPHA:
        return 0, 0, 0, 0
    red, green, blue = (
        min(max(round((value - (1.0 - alpha) * spill) / alpha), 0), 255)
        for value, spill in zip(colour, key, strict=True)
    )
    return _despilled((red, green, blue, round(alpha * 255)))


def _despilled(pixel: RGBA) -> RGBA:
    """A see-through pixel left no more magenta than SPILL_LEFT."""
    red, green, blue, alpha = pixel
    over = magenta(red, green, blue) - SPILL_LEFT
    if over <= 0 or alpha == 255:
        return pixel
    return max(red - over, 0), green, max(blue - over, 0), alpha


def warmed(pixel: RGBA) -> RGBA:
    """A pixel with the key's bleed out of it: a brown where it leant magenta or mauve."""
    red, green, blue, alpha = pixel
    over = magenta(red, green, blue)
    if over > BLED:
        red, blue = max(round(red - over * WARM_RED), green), round(green * WARM_BLUE)
    if is_maroon(red, green, blue):
        # As far as blue stands over a brown's, so a red with none of it is left as it is.
        bled = min(max((blue / green - BROWN_BLUE) / BROWN_FADE, 0.0), 1.0)
        red = round(red + (min(red, green * BROWN_RED) - red) * bled)
        blue = min(blue, round(green * BROWN_BLUE))
    return red, green, blue, alpha


def iron(pixel: RGBA) -> RGBA:
    """A pixel of a thing of wire, whose ink is nearly black and holds no wine."""
    red, green, blue, alpha = pixel
    if max(red, green, blue) >= INK:
        return pixel
    return min(red, green + INK_RED), green, min(blue, round(green * INK_BLUE)), alpha


def is_maroon(red: int, green: int, blue: int) -> bool:
    """True for a dark dull red, which reads as mauve when blue stands beside its green."""
    dark = 0.299 * red + 0.587 * green + 0.114 * blue <= MAROON_LUMA
    return dark and green * MAROON[0] < red < green * MAROON[1]


def copy_patch(image: Image.Image, source: tuple[int, int], target: Box, feather: int = 0) -> None:
    """Paints target over with the patch of its size whose corner is at source.

    With a feather, the patch is all there from that many pixels in from its edges and fades
    out to them, so a repair among stains has no seam.
    """
    left, top, right, bottom = target
    end = (source[0] + right - left, source[1] + bottom - top)
    patch = image.crop((*source, *end))
    if not feather:
        image.paste(patch, (left, top))
        return
    mask = Image.new("L", patch.size, 0)
    mask.paste(255, (feather, feather, patch.width - feather, patch.height - feather))
    ramp = mask.filter(ImageFilter.GaussianBlur(feather / 2)).point(lambda v: min(v * 2, 255))
    image.paste(patch, (left, top), ramp)


def calm(image: Image.Image, quiet: dict[str, Any]) -> None:
    """Quiets the ground inside a box to its own middle colour, for words to be read on.

    quiet holds the box, the share of the grain kept, how far the quiet fades in, in pixels
    (feather), and for a ground too dark for ink the colour it is tinted to and how far.
    """
    box: Box = tuple(quiet["box"])
    feather: int = quiet["feather"]
    patch = image.crop(box)
    alpha = patch.getchannel("A")
    middle = middle_colour(patch.convert("RGB"), alpha)
    if "tint" in quiet:
        tint = bytes.fromhex(quiet["tint"])
        middle = tuple(
            round(own + (other - own) * quiet["share"])
            for own, other in zip(middle, tint, strict=True)
        )
    ground = Image.new("RGBA", patch.size, (*middle, 255))
    made = Image.blend(ground, patch, quiet["keep"])
    made.putalpha(alpha)
    mask = Image.new("L", patch.size, 0)
    mask.paste(255, (feather, feather, patch.width - feather, patch.height - feather))
    image.paste(made, box[:2], mask.filter(ImageFilter.GaussianBlur(feather / 2)))


def cut(sheets: list[Image.Image], spec: dict[str, Any]) -> list[Image.Image]:
    """One part from every version of its keyed sheet, all of one size."""
    pieces = []
    for sheet in sheets:
        whole = sheet.copy()
        for copied in spec.get("copies", []):
            copy_patch(whole, tuple(copied["from"]), tuple(copied["to"]), copied.get("feather", 0))
        quiets = spec.get("calm", [])
        for quiet in quiets if isinstance(quiets, list) else [quiets]:
            calm(whole, quiet)
        if "glass" in spec:
            glass(whole, spec["glass"])
        pieces.append(whole.crop(tuple(spec["box"])))
    held = pieces[0].getchannel("A")
    for piece in pieces[1:]:
        held = ImageChops.lighter(held, piece.getchannel("A"))
    box = held.getbbox()
    if box is None:
        raise ValueError("a part's box holds nothing but the key")
    sized = [_sized(piece.crop(box), spec["scale"]) for piece in pieces]
    if not spec.get("rose", False):
        for piece in sized:
            out = [warmed(pixel) for pixel in piece.getdata()]
            piece.putdata([iron(pixel) for pixel in out] if spec.get("iron", False) else out)
    return sized


def _sized(piece: Image.Image, scale: float) -> Image.Image:
    """A trimmed part at the size it is drawn, with CLEAR pixels round it."""
    size = (max(1, round(piece.width * scale)), max(1, round(piece.height * scale)))
    # Scaled with its alpha multiplied in, so a clear pixel's colour never bleeds in.
    small = piece.convert("RGBa").resize(size, Image.Resampling.LANCZOS).convert("RGBA")
    # What the filter rings past the edge is too faint to see and holds no true colour.
    clean = [
        _despilled(pixel) if pixel[3] >= LEAST_ALPHA else (0, 0, 0, 0) for pixel in small.getdata()
    ]
    small.putdata(clean)
    made = Image.new("RGBA", (size[0] + 2 * CLEAR, size[1] + 2 * CLEAR), (0, 0, 0, 0))
    made.paste(small, (CLEAR, CLEAR))
    return made


def run(data: dict[str, Any], sheets: Path, root: Path) -> None:
    """Cuts every backdrop and part data names out of the sheets folder, under root."""
    rooms = data["rooms"]
    for room in rooms if isinstance(rooms, list) else [rooms]:
        for target, source in room["from"].items():
            with Image.open(sheets / source) as image:
                painting = image.convert("RGB")
            if "tone" in room:
                painting = toned(painting, room["tone"])
            _save(painting.crop(tuple(room["crop"])), root / target)
    keyed: dict[tuple[str, str], Image.Image] = {}
    for folder, version in data["sheets"].items():
        for name, source in version.items():
            if name != "suffix":
                with Image.open(sheets / source) as image:
                    keyed[folder, name] = key_out(image)
    folders = list(data["sheets"])
    prefix = data.get("prefix", PREFIX)
    for part, spec in data["parts"].items():
        pieces = cut([keyed[folder, spec["sheet"]] for folder in folders], spec)
        for folder, piece in zip(folders, pieces, strict=True):
            suffix = data["sheets"][folder]["suffix"]
            _save(piece, root / folder / f"{prefix}{part}{suffix}.png")
    for spec in data.get("paintings", {}).values():
        for target, source in spec["from"].items():
            with Image.open(sheets / source["file"]) as image:
                shift = tuple(source.get("shift", (0, 0)))
                state = painted_state(image, spec, shift, source.get("torn"))
            left, top = spec["crop"][:2]
            box = outline_box([(x - left, y - top) for x, y in spec["outline"]])
            place = (box[0] + left, box[1] + top, box[2] + left, box[3] + top)
            if "shade" in source:
                with Image.open(root / source["shade"]["over"]) as painting:
                    shade = source["shade"]
                    lift = shade.get("light", 1.0)
                    state = shaded(state, painting.crop(place), shade["share"], lift)
            if "keep" in source:
                keep = source["keep"]
                with Image.open(root / keep["of"]) as painting:
                    state = kept(state, painting.crop(place), keep["share"], keep["light"])
            lifted = "ink_over" if "ink_over" in source else "paint_over"
            if lifted in source:
                edge = state.getchannel("A")
                lifter = inked if lifted == "ink_over" else painted_over
                with Image.open(root / source[lifted]) as painting:
                    state = joined(lifter(state, painting.crop(place)))
                state = lightened(state, source.get("light", 1.0))
                by = tuple(source.get("move", (0, 0)))
                state = moved(state, by, edge, source.get("scale", 1.0))
                if "clear" in source:
                    state = kept_clear(state, edge, *source["clear"])
            _save(state, root / target)
            if "lit" in source:
                with Image.open(root / source["lit"]["on"]) as cloth:
                    through = threaded(state, cloth, source["lit"]["share"])
                _save(through, root / source["lit"]["to"])


def _save(image: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, format="PNG", optimize=False, compress_level=9)


def main() -> None:
    """Cuts every backdrop and part into place under --root."""
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("sheets", type=Path)
    parser.add_argument("--data", type=Path, default=DATA_PATH)
    parser.add_argument("--root", type=Path, default=DATA_PATH.parent.parent)
    args = parser.parse_args()
    run(json.loads(args.data.read_text(encoding="utf-8")), args.sheets, args.root)
    print(f"cut {args.data.name} into {args.root}")


if __name__ == "__main__":
    main()
