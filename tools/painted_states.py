"""States and lettering of a thing that is part of a page's painting (ADR 0045).

A thing that is part of a page's painting, as the title's cloth is, has its other states
painted as edits of a crop of that painting (`paintings` in the data). Each is cut by the
thing's outline on the painting, a little inside its ink and soft at its edge, to the box
that holds the outline, so the game lays it over the painting where the thing is. An edit
that came back a few pixels off its crop is moved by its `shift` first, and where part of
the thing is torn off in one state (`torn`), the cut is clear there and keeps its box, so
the painting under it shows through the tear. Where an edit
only letters or marks the thing (`ink_over` names the painting it edited, or `paint_over`
where the paint may be lighter than its ground), the cut keeps
only what the edit darkened: the ink's own colour, and as much of it as it took to darken
the painting that far, so the game lays the lettering over the thing in any of its states
and the cloth under it still shows through. Only ink joined to a heavy stroke is kept, so a
fold the edit happened to redraw darker is not lettering; and the ink can be drawn a
little smaller about its middle (`scale`) and moved a few pixels on the thing (`move`), to
stand clear of its edge and of what else is on it, and is cut to the thing again. Paint that
ran from it toward the thing's edge can be made to end short of the edge (`clear`).

A lit state stays the same thing with light in it: where a state names the painting it was
edited from (`shade`), whatever that painting holds darker than the cloth beside it, its
folds, creases and stains, is multiplied back into the state, and the painting's own picture
can be kept in it, lifted lighter (`keep`), so the state is that thing and not another laid
in its place. And lettering that lies on a
lit state can have that state's weave drawn through it (`lit`): where the cloth is lighter
than the cloth beside it, between its threads, the ink is thinner, as light comes through
inked cloth.

`tools/cut_store_parts.py` runs these over what its data names.
"""

from typing import Any

from PIL import Image, ImageChops, ImageDraw, ImageFilter

# A pixel fainter than this is dropped.
LEAST_ALPHA = 24
# An edit redraws its whole crop a little: a pixel left this share of the painting's
# lightness or more holds no ink, and one left this share or less is all ink.
INK_NONE, INK_FULL = 0.86, 0.34
# Paint may be lighter than its ground or darker. A pixel whose strongest channel moved
# this share of the scale or less holds none of it, and one that moved this much is all paint.
PAINT_NONE, PAINT_FULL = 0.12, 0.3
# Ink this strong, and at least this many pixels through, is a heavy stroke.
HEAVY, HEAVY_THROUGH = 153, 5
# The cloth beside a pixel is the lightest within SHADE_NEAR pixels, softened over
# SHADE_SOFT; a pixel is never shaded to less than SHADE_LEAST of the state's own light.
SHADE_NEAR, SHADE_SOFT, SHADE_LEAST = 9, 6.0, 0.45
# A weave's threads are told from the cloth within WEAVE_NEAR pixels; a pixel this much
# lighter than that, as a share of it, is wholly a gap between threads.
WEAVE_NEAR, WEAVE_GAP = 2.5, 0.06

Box = tuple[int, int, int, int]


def painted_state(
    edit: Image.Image,
    spec: dict[str, Any],
    shift: tuple[int, int],
    torn: list[list[float]] | None = None,
) -> Image.Image:
    """A thing's other state, cut from an edit of a crop of its painting by its outline.

    spec holds the crop's box on the painting, the thing's outline in the painting's
    pixels, how far inside the outline the cut is whole (inset) and how soft its edge is
    (feather). torn is what is torn off the thing in this state, an outline in the
    painting's pixels: the cut is clear inside it. The result is the box that holds the
    thing's outline, torn or not, at the painting's own scale.
    """
    left, top, right, bottom = spec["crop"]
    whole = edit.convert("RGB").resize((right - left, bottom - top), Image.Resampling.LANCZOS)
    whole = ImageChops.offset(whole, *shift)
    outline = [(x - left, y - top) for x, y in spec["outline"]]
    mask = Image.new("L", whole.size, 0)
    ImageDraw.Draw(mask).polygon(outline, fill=255)
    if torn:
        ImageDraw.Draw(mask).polygon([(x - left, y - top) for x, y in torn], fill=0)
    mask = mask.filter(ImageFilter.MinFilter(2 * spec["inset"] + 1))
    mask = mask.filter(ImageFilter.GaussianBlur(spec["feather"]))
    made = whole.convert("RGBA")
    made.putalpha(mask.point(lambda value: value if value >= LEAST_ALPHA else 0))
    return made.crop(outline_box(outline))


def inked(state: Image.Image, under: Image.Image) -> Image.Image:
    """What a painted state darkened of the painting under it, as ink of its own.

    Both are the same box of the painting. Where the state is darker, the result holds the
    ink's colour and how much of it lies there, so that laid over the painting it gives the
    state again; where it is not, nothing. The state's own edge is kept.
    """
    made = Image.new("RGBA", state.size, (0, 0, 0, 0))
    out = made.load()
    over = state.load()
    base = under.convert("RGB").load()
    for y in range(state.height):
        for x in range(state.width):
            red, green, blue, edge = over[x, y]
            ground = base[x, y]
            left = _light(red, green, blue) / max(_light(*ground), 1.0)
            share = min(max((INK_NONE - left) / (INK_NONE - INK_FULL), 0.0), 1.0)
            alpha = round(share * edge)
            if alpha < LEAST_ALPHA:
                continue
            ink = (
                min(max(round((seen - (1.0 - share) * was) / share), 0), 255)
                for seen, was in zip((red, green, blue), ground, strict=True)
            )
            out[x, y] = (*ink, alpha)
    return made


def painted_over(state: Image.Image, under: Image.Image) -> Image.Image:
    """What a painted state painted on the painting under it, as paint of its own.

    As inked, for lettering in a paint lighter than its ground, as gold on a red banner is,
    with a darker shadow beside it: how much paint lies on a pixel is how far its strongest
    channel moved from the painting's.
    """
    made = Image.new("RGBA", state.size, (0, 0, 0, 0))
    out = made.load()
    over = state.load()
    base = under.convert("RGB").load()
    for y in range(state.height):
        for x in range(state.width):
            *seen, edge = over[x, y]
            ground = base[x, y]
            far = max(abs(new - was) for new, was in zip(seen, ground, strict=True)) / 255
            share = min(max((far - PAINT_NONE) / (PAINT_FULL - PAINT_NONE), 0.0), 1.0)
            alpha = round(share * edge)
            if alpha < LEAST_ALPHA:
                continue
            paint = (
                min(max(round((new - (1.0 - share) * was) / share), 0), 255)
                for new, was in zip(seen, ground, strict=True)
            )
            out[x, y] = (*paint, alpha)
    return made


def lightened(paint: Image.Image, light: float | list[float]) -> Image.Image:
    """Paint lifted by light, never past white.

    For lettering that came back too near its ground to be read on it. light is one
    number for the whole of the paint, or one each for its red, green and blue, which
    also brings its colour toward another's: a gold toward the gold beside it.
    """
    red, green, blue, alpha = paint.split()
    each = light if isinstance(light, list) else [light] * 3
    lifted = [
        band.point(lambda value, by=by: min(round(value * by), 255))
        for band, by in zip((red, green, blue), each, strict=True)
    ]
    return Image.merge("RGBA", (*lifted, alpha))


def joined(ink: Image.Image) -> Image.Image:
    """Ink with only what is joined to a heavy stroke kept.

    A stroke's thin runs and dry edges stay, and marks that stand apart from every stroke go.
    """
    alpha = ink.getchannel("A")
    any_ink = alpha.point(lambda value: 255 if value >= LEAST_ALPHA else 0)
    kept = alpha.point(lambda value: 255 if value >= HEAVY else 0)
    kept = kept.filter(ImageFilter.MinFilter(HEAVY_THROUGH))
    # Grown through the ink a pixel at a time until it grows no more.
    while True:
        grown = ImageChops.darker(kept.filter(ImageFilter.MaxFilter(3)), any_ink)
        if grown.tobytes() == kept.tobytes():
            break
        kept = grown
    made = ink.copy()
    made.putalpha(ImageChops.darker(alpha, kept))
    return made


def moved(
    ink: Image.Image, by: tuple[int, int], edge: Image.Image, scale: float = 1.0
) -> Image.Image:
    """Ink scaled about its picture's middle, moved by some pixels and cut to its thing.

    No more of it is left anywhere than edge, the thing's own cut, has.
    """
    made = Image.new("RGBA", ink.size, (0, 0, 0, 0))
    if scale != 1.0:
        size = (round(ink.width * scale), round(ink.height * scale))
        # Scaled with its alpha multiplied in, so a clear pixel's colour never bleeds in.
        ink = ink.convert("RGBa").resize(size, Image.Resampling.LANCZOS).convert("RGBA")
        by = (by[0] + (made.width - size[0]) // 2, by[1] + (made.height - size[1]) // 2)
    made.paste(ink, by)
    made.putalpha(ImageChops.darker(made.getchannel("A"), edge))
    return made


def kept_clear(ink: Image.Image, edge: Image.Image, clear: int, soft: int) -> Image.Image:
    """Ink that ends clear of its thing's edge.

    None of it is left within clear pixels of where edge, the thing's own cut, ends, and
    over the soft pixels before that it thins to nothing, so paint that ran toward the
    edge tapers off short of it and is not cut across.
    """
    whole = edge.point(lambda value: 255 if value >= 128 else 0)
    inside = whole.filter(ImageFilter.MinFilter(2 * clear + 1))
    ramp = whole.filter(ImageFilter.MinFilter(2 * clear + soft + 1 - soft % 2))
    ramp = ImageChops.darker(ramp.filter(ImageFilter.GaussianBlur(soft / 2.0)), inside)
    alpha = ink.getchannel("A")
    # Well inside the thing the ink is left exactly as it was.
    untouched = ramp.point(lambda value: 255 if value >= 250 else 0)
    made = ink.copy()
    made.putalpha(Image.composite(alpha, ImageChops.multiply(alpha, ramp), untouched))
    return made


def shaded(state: Image.Image, under: Image.Image, share: float, light: float = 1.0) -> Image.Image:
    """A painted state with the shading of the painting under it multiplied back in.

    What the painting holds darker than the lightest cloth near it, its folds, creases and
    stains, darkens the state by share of as much, so the state is the same thing lit.
    light then lifts the whole state, for an edit that came back no lighter than its
    painting.
    """
    tone = under.convert("L")
    near = tone.filter(ImageFilter.MaxFilter(2 * SHADE_NEAR + 1))
    near = near.filter(ImageFilter.GaussianBlur(SHADE_SOFT))
    made = state.copy()
    out = made.load()
    here = tone.load()
    beside = near.load()
    for y in range(state.height):
        for x in range(state.width):
            red, green, blue, alpha = out[x, y]
            if alpha == 0:
                continue
            kept = min(here[x, y] / max(beside[x, y], 1), 1.0)
            kept = max(1.0 - share * (1.0 - kept), SHADE_LEAST) * light
            shown = (min(round(value * kept), 255) for value in (red, green, blue))
            out[x, y] = (*shown, alpha)
    return made


def kept(state: Image.Image, under: Image.Image, share: float, light: float) -> Image.Image:
    """A painted state with the painting under it, lifted by light, kept in it by share.

    A lit state painted as a new surface reads as another thing laid in the first one's
    place. With the painting's own picture mixed back in, lighter, it is the thing itself
    with the state's light and marks in it: at share 1 the painting lifted, at 0 the edit.
    """
    lit = lightened(under.convert("RGBA"), light).convert("RGB")
    made = Image.blend(state.convert("RGB"), lit, share)
    made.putalpha(state.getchannel("A"))
    return made


def threaded(ink: Image.Image, cloth: Image.Image, share: float) -> Image.Image:
    """Ink with a lit cloth's weave drawn through it.

    Where the cloth is lighter than the cloth just beside it, between its threads, the ink
    is thinner by up to share, so the light that comes through the cloth comes through the
    ink too. cloth is the lit state the ink lies on, of the ink's own size.
    """
    light = cloth.convert("L")
    beside = light.filter(ImageFilter.GaussianBlur(WEAVE_NEAR)).load()
    here = light.load()
    made = ink.copy()
    out = made.load()
    for y in range(ink.height):
        for x in range(ink.width):
            red, green, blue, alpha = out[x, y]
            if alpha == 0:
                continue
            gap = (here[x, y] / max(beside[x, y], 1) - 1.0) / WEAVE_GAP
            thin = 1.0 - share * min(max(gap, 0.0), 1.0)
            out[x, y] = (red, green, blue, round(alpha * thin))
    return made


def _light(red: float, green: float, blue: float) -> float:
    """How light a colour is, from 0 to 255."""
    return 0.299 * red + 0.587 * green + 0.114 * blue


def outline_box(outline: list[tuple[float, float]]) -> Box:
    """The box that holds an outline."""
    across = [point[0] for point in outline]
    down = [point[1] for point in outline]
    return int(min(across)), int(min(down)), int(max(across)), int(max(down))
