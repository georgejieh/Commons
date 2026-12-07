"""Proves the rule remover: a ruled page comes back unruled, an unruled page unchanged."""

import random
from pathlib import Path

from PIL import Image, ImageDraw

import unrule_page

BOX = (10, 10, 150, 190)
PAPER = (236, 224, 196, 255)
RULE = (150, 160, 175, 255)
MARGIN = (190, 70, 60, 255)
RULE_ROWS = (40, 66, 92, 118, 144)
MARGIN_COLUMN = 36


def _paper(seed: int) -> Image.Image:
    """A page of paper with a seeded grain and one soft stain, and no rules."""
    shuffle = random.Random(seed)
    page = Image.new("RGBA", (160, 200), PAPER)
    pixels = page.load()
    for y in range(page.height):
        for x in range(page.width):
            grain = shuffle.randint(-3, 3)
            pixels[x, y] = (PAPER[0] + grain, PAPER[1] + grain, PAPER[2] + grain, 255)
    ImageDraw.Draw(page).ellipse((90, 120, 130, 150), fill=(222, 204, 170, 255))
    return page


def _ruled(seed: int) -> Image.Image:
    page = _paper(seed)
    draw = ImageDraw.Draw(page)
    for y in RULE_ROWS:
        draw.line((BOX[0], y, BOX[2] - 1, y), fill=RULE)
    draw.line((MARGIN_COLUMN, BOX[1], MARGIN_COLUMN, BOX[3] - 1), fill=MARGIN)
    return page


def _darkest_row(page: Image.Image, y: int) -> float:
    """How dark a row is on average, across the box."""
    pixels = page.load()
    row = [unrule_page._ink(pixels[x, y]) for x in range(BOX[0], BOX[2])]
    return sum(row) / len(row)


def test_a_ruled_page_comes_back_unruled() -> None:
    page, rows, columns = unrule_page.unrule(_ruled(1), BOX)
    for y in RULE_ROWS:
        assert y in rows
    assert MARGIN_COLUMN in columns
    clean = _paper(1)
    for y in RULE_ROWS:
        assert abs(_darkest_row(page, y) - _darkest_row(clean, y)) < 4.0
    again, rows_again, columns_again = unrule_page.unrule(page, BOX)
    assert rows_again == [] and columns_again == []
    assert again.tobytes() == page.tobytes()


def test_an_unruled_page_comes_back_byte_identical(tmp_path: Path) -> None:
    source = tmp_path / "page.png"
    _paper(2).save(source)
    with Image.open(source) as image:
        page, rows, columns = unrule_page.unrule(image, BOX)
    assert rows == [] and columns == []
    out = tmp_path / "out.png"
    page.save(out)
    with Image.open(source) as before, Image.open(out) as after:
        assert before.convert("RGBA").tobytes() == after.tobytes()
