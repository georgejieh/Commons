"""Edits the cutter makes to one painted sheet or painting: clear glass and a tamed glare.

Both are data-driven by `tools/cut_store_parts.py`, which says what they do in its own
account of the cut.
"""

from typing import Any

from PIL import Image, ImageFilter, ImageStat

RGB = tuple[int, int, int]

# The colour of clear glass, and the alpha it has at the least and, where the painting has a
# highlight or a crack, at the most; a highlight is this much brighter than the glass.
GLASS_TINT = (236, 228, 206)
GLASS_ALPHA = (0.10, 0.22)
GLASS_SPREAD = 60.0


def glass(image: Image.Image, lenses: list[dict[str, Any]]) -> None:
    """Makes the inside of every lens clear glass: GLASS_TINT at a faint alpha.

    A highlight or a crack (brighter than the lens's own middle) adds alpha, never colour.
    """
    pixels = image.load()
    for lens in lenses:
        (cx, cy), (rx, ry) = lens["centre"], lens["radii"]
        spots = [
            (x, y)
            for y in range(int(cy - ry), int(cy + ry) + 2)
            for x in range(int(cx - rx), int(cx + rx) + 2)
            if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0
        ]
        lumas = [_luma(pixels[spot][:3]) for spot in spots]
        middle = sorted(lumas)[len(lumas) // 2]
        for spot, luma in zip(spots, lumas, strict=True):
            lit = min(max((luma - middle) / GLASS_SPREAD, 0.0), 1.0)
            share = GLASS_ALPHA[0] + (GLASS_ALPHA[1] - GLASS_ALPHA[0]) * lit
            pixels[spot] = (*GLASS_TINT, round(share * 255))


def _luma(colour: tuple[int, ...]) -> float:
    return 0.299 * colour[0] + 0.587 * colour[1] + 0.114 * colour[2]


def toned(image: Image.Image, tone: dict[str, Any]) -> Image.Image:
    """The painting with a glare brought down: its highlights, in a feathered box."""
    left, top, right, bottom = tone["box"]
    feather: int = tone["feather"]
    reach = 2 * feather
    width, height = image.size
    region = (
        max(left - reach, 0),
        max(top - reach, 0),
        min(right + reach, width),
        min(bottom + reach, height),
    )
    origin = (left - reach, top - reach)
    mask = Image.new("L", (right - left + 2 * reach, bottom - top + 2 * reach), 0)
    # A side of the box on the painting's edge runs on to the edge of its mask.
    mask.paste(
        255,
        (
            0 if left <= 0 else reach,
            0 if top <= 0 else reach,
            mask.width if right >= width else mask.width - reach,
            mask.height if bottom >= height else mask.height - reach,
        ),
    )
    # Doubled, so the whole of the box is at full strength and the fade lies outside it.
    mask = mask.filter(ImageFilter.GaussianBlur(feather / 2)).point(lambda v: min(v * 2, 255))
    mask = mask.crop(
        (region[0] - origin[0], region[1] - origin[1], region[2] - origin[0], region[3] - origin[1])
    )
    patch = image.crop(region)
    wood = _wood(image, tone["box"], 4 * feather)
    made = [
        _brought_down(pixel, weight / 255, tone["knee"], tone["amount"], wood)
        for pixel, weight in zip(patch.getdata(), mask.getdata(), strict=True)
    ]
    patch.putdata(made)
    result = image.copy()
    result.paste(patch, region[:2])
    return result


def _wood(image: Image.Image, box: tuple[int, int, int, int], span: int) -> RGB:
    """The middle colour of the wood in a band of span pixels each side of the box."""
    left, top, right, bottom = box
    width = image.width
    bands = [
        (max(left - span, 0), top, left, bottom),
        (right, top, min(right + span, width), bottom),
    ]
    colours = [ImageStat.Stat(image.crop(band)).median for band in bands if band[0] < band[2]]
    return tuple(round(sum(c[i] for c in colours) / len(colours)) for i in range(3))  # type: ignore[return-value]


def _brought_down(pixel: RGB, weight: float, knee: float, amount: float, wood: RGB) -> RGB:
    """A pixel with the excess of its luma over the knee cut by amount, by weight.

    What is cut is also taken from the pixel's own hue, a yellow-white that would go olive as it
    darkens, and given the wood's, in the same measure.
    """
    luma = _luma(pixel)
    if luma <= knee or weight <= 0.0:
        return pixel
    cut = weight * (1.0 - (knee + (luma - knee) * (1.0 - amount)) / luma)
    pull = min(cut, 1.0)
    grain = (1.0 - cut) * luma / _luma(wood)
    return tuple(
        min(round(own * (1.0 - cut) * (1.0 - pull) + base * grain * pull), 255)
        for own, base in zip(pixel, wood, strict=True)
    )  # type: ignore[return-value]
