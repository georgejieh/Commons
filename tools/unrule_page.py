"""Takes the printed rules out of a painted ruled page, leaving its paper, stains and edges.

    python tools/unrule_page.py IN.png OUT.png --box 58,48,330,592

The table's ledger page was cleaned this way, both its painted page and its stage-0 page,
and the table's two atlases were then re-packed with tools/pack_atlas.py. The game draws
the rules in code from the ledger's rows. A page cut again from its source sheet comes back
ruled and needs this run again.

Inside the box, every thin rule that runs the box's width or height is painted out from the
paper just beside it, a column or a row at a time, so the grain and the stains carry
across. The output is deterministic and idempotent: a page with no rules left comes back
unchanged.
"""

import argparse
import statistics

from PIL import Image

# How many pixels on either side of a rule its paper is read from.
REACH = 4
# How much darker (or redder) than the paper around it a line of pixels must be to count as a rule.
DEPTH = 1.5
# How far along the box a rule must run to count as one, 0 to 1.
RUN = 0.6


def _ink(pixel: tuple[int, int, int, int]) -> float:
    """How far a pixel is from bright paper: darkness, with red ink counted too."""
    red, green, blue, _alpha = pixel
    return (255 - green) * 0.6 + (255 - blue) * 0.4 + max(red - green - 60, 0) * 0.5


def _rules(lines: list[list[float]]) -> list[int]:
    """The indexes of the lines that stand out from their neighbours along most of their run."""
    found: list[int] = []
    for index in range(REACH, len(lines) - REACH):
        near = [
            lines[other]
            for other in range(index - REACH, index + REACH + 1)
            if abs(other - index) >= 2
        ]
        over = 0
        for at, value in enumerate(lines[index]):
            if value - statistics.median(row[at] for row in near) > DEPTH:
                over += 1
        if over >= RUN * len(lines[index]):
            found.append(index)
    return found


def _spread(found: list[int], limit: int) -> list[int]:
    """Each rule with the pixel either side of it, where its ink bleeds."""
    wide: set[int] = set()
    for index in found:
        wide.update(other for other in (index - 1, index, index + 1) if 0 <= other < limit)
    return sorted(wide)


def _fill(
    values: list[tuple[int, int, int, int]], marked: set[int], index: int
) -> tuple[int, int, int, int]:
    """The paper for a marked pixel: the nearest clean pixels either side, by distance."""
    below = next((other for other in range(index - 1, -1, -1) if other not in marked), None)
    above = next((other for other in range(index + 1, len(values)) if other not in marked), None)
    if below is None and above is None:
        return values[index]
    if below is None or above is None:
        return values[above if below is None else below]
    share = (index - below) / (above - below)
    low, high = values[below], values[above]
    return tuple(round(low[part] * (1 - share) + high[part] * share) for part in range(4))


def unrule(
    image: Image.Image, box: tuple[int, int, int, int]
) -> tuple[Image.Image, list[int], list[int]]:
    """The page with the rules inside box painted out, and the rows and columns that held them."""
    page = image.convert("RGBA")
    left, top, right, bottom = box
    pixels = page.load()
    rows = [[_ink(pixels[x, y]) for x in range(left, right)] for y in range(top, bottom)]
    columns = [[_ink(pixels[x, y]) for y in range(top, bottom)] for x in range(left, right)]
    row_rules = _spread(_rules(rows), bottom - top)
    column_rules = _spread(_rules(columns), right - left)
    marked_rows = set(row_rules)
    for x in range(left, right):
        values = [pixels[x, y] for y in range(top, bottom)]
        for index in row_rules:
            pixels[x, top + index] = _fill(values, marked_rows, index)
    marked_columns = set(column_rules)
    for y in range(top, bottom):
        values = [pixels[x, y] for x in range(left, right)]
        for index in column_rules:
            pixels[left + index, y] = _fill(values, marked_columns, index)
    return page, [top + index for index in row_rules], [left + index for index in column_rules]


def main() -> None:
    """Cleans one page and prints the rows and columns it painted out."""
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("source")
    parser.add_argument("out")
    parser.add_argument(
        "--box", required=True, help="left,top,right,bottom of the ruled paper, in pixels"
    )
    args = parser.parse_args()
    box = tuple(int(part) for part in args.box.split(","))
    page, rows, columns = unrule(Image.open(args.source), box)
    page.save(args.out)
    print(f"rows {rows}")
    print(f"columns {columns}")


if __name__ == "__main__":
    main()
