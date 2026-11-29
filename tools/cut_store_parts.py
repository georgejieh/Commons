"""Cuts the state store's room and its parts out of the painted concept sheets (ADR 0044).

The parts are painted on sheets of one flat key colour, each sheet twice: as it looks at
corruption stage 0, and decayed. `tools/store_parts.json` says where each part lies, how
large the game draws it and what is done to it, and which painting becomes which backdrop.

For each part:

1. Cut its box from both versions of its sheet.
2. Key the sheet's colour out by how magenta a pixel is, since the painted key is never
   exact, with the key's share taken back out of every edge pixel, so no pink fringe is
   left. Only pixels within reach of the key are touched, so a faded rose stays.
3. Copy or calm a patch, where the part says so: a nine-slice middle that must not hold a
   clip, or a ground a price is printed on, which stays quiet however worn the part is.
4. Trim both versions to the one box that holds either, so a part keeps its place, and its
   nine-slice margins, from stage to stage, with CLEAR pixels of clear edge.
5. Scale to the size it is drawn at, and save. A part with `edge` also gets a white ring
   round its shape, `<part>_edge`, which the game inks gold round what has the focus.

The output is deterministic: the same sheets always give byte-identical files.

    python tools/cut_store_parts.py SHEETS_DIR [--root .]
"""

import argparse
import json
from pathlib import Path
from typing import Any

from PIL import Image, ImageChops, ImageFilter

DATA_PATH = Path(__file__).resolve().parent / "store_parts.json"
PREFIX = "ui_store_"
# Clear pixels kept round a part.
CLEAR = 2
# How wide the ring round a focused part is, in saved pixels.
EDGE = 3
# A pixel this magenta (the lesser of red and blue, less green) or more is all key.
KEY_FULL = 190
# A pixel this magenta or less is all part.
KEY_NONE = 60
# How far from a pixel of key a pixel may lie and still hold some of it, in sheet pixels.
KEY_REACH = 3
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


def copy_patch(image: Image.Image, source: tuple[int, int], target: Box) -> None:
    """Paints target over with the patch of its size whose corner is at source."""
    left, top, right, bottom = target
    end = (source[0] + right - left, source[1] + bottom - top)
    image.paste(image.crop((*source, *end)), (left, top))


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


def ring(part: Image.Image) -> Image.Image:
    """A white ring EDGE wide round a part, on a picture EDGE larger than it all round."""
    shape = Image.new("L", (part.width + 2 * EDGE, part.height + 2 * EDGE), 0)
    shape.paste(part.getchannel("A"), (EDGE, EDGE))
    grown = shape.filter(ImageFilter.MaxFilter(2 * EDGE + 1)).filter(ImageFilter.GaussianBlur(0.6))
    made = Image.new("RGBA", shape.size, (255, 255, 255, 255))
    made.putalpha(ImageChops.subtract(grown, shape))
    return made


def cut(sheets: list[Image.Image], spec: dict[str, Any]) -> list[Image.Image]:
    """One part from every version of its keyed sheet, all of one size."""
    pieces = []
    for sheet in sheets:
        whole = sheet.copy()
        for copied in spec.get("copies", []):
            copy_patch(whole, tuple(copied["from"]), tuple(copied["to"]))
        if "calm" in spec:
            calm(whole, spec["calm"])
        pieces.append(whole.crop(tuple(spec["box"])))
    held = pieces[0].getchannel("A")
    for piece in pieces[1:]:
        held = ImageChops.lighter(held, piece.getchannel("A"))
    box = held.getbbox()
    if box is None:
        raise ValueError("a part's box holds nothing but the key")
    return [_sized(piece.crop(box), spec["scale"]) for piece in pieces]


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
    for target, source in rooms["from"].items():
        with Image.open(sheets / source) as image:
            _save(image.convert("RGB").crop(tuple(rooms["crop"])), root / target)
    keyed: dict[tuple[str, str], Image.Image] = {}
    for folder, version in data["sheets"].items():
        for name, source in version.items():
            if name != "suffix":
                with Image.open(sheets / source) as image:
                    keyed[folder, name] = key_out(image)
    folders = list(data["sheets"])
    for part, spec in data["parts"].items():
        pieces = cut([keyed[folder, spec["sheet"]] for folder in folders], spec)
        for folder, piece in zip(folders, pieces, strict=True):
            suffix = data["sheets"][folder]["suffix"]
            _save(piece, root / folder / f"{PREFIX}{part}{suffix}.png")
            if spec.get("edge", False):
                _save(ring(piece), root / folder / f"{PREFIX}{part}_edge{suffix}.png")


def _save(image: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, format="PNG", optimize=False, compress_level=9)


def main() -> None:
    """Cuts every backdrop and part into place under --root."""
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("sheets", type=Path)
    parser.add_argument("--root", type=Path, default=DATA_PATH.parent.parent)
    args = parser.parse_args()
    run(json.loads(DATA_PATH.read_text(encoding="utf-8")), args.sheets, args.root)
    print(f"cut the store into {args.root}")


if __name__ == "__main__":
    main()
