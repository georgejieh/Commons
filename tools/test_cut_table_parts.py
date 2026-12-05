"""Proves the table's cutting: clear lenses, a tamed glare, several crops, a feathered repair."""

import filecmp
import json
from pathlib import Path

import pytest
from PIL import Image, ImageDraw

import cut_store_parts as cutter
import glass_and_glare as glare

ROOT = Path(cutter.__file__).resolve().parent.parent
KEY = (250, 2, 251)
GOLD = (190, 150, 40)
# The most magenta a pixel of clear glass may be, and the least and most alpha it may have.
LENS_MAGENTA = 5
ALPHA_MOST = round(glare.GLASS_ALPHA[1] * 255) + 1
ALPHA_LEAST = round(glare.GLASS_ALPHA[0] * 255) - 1
LENS = {"centre": [60, 50], "radii": [40, 30]}


def _inside(x: int, y: int, lens: dict = LENS) -> bool:
    (cx, cy), (rx, ry) = lens["centre"], lens["radii"]
    return ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0


def _spectacles(mauve: tuple[int, int, int]) -> Image.Image:
    """A wire ring on the key, its lens the key's colour dulled to mauve, with a gold crack."""
    sheet = Image.new("RGB", (120, 100), KEY)
    draw = ImageDraw.Draw(sheet)
    draw.ellipse((17, 17, 103, 83), fill=GOLD)
    draw.ellipse((20, 20, 100, 80), fill=mauve)
    draw.line((40, 40, 80, 60), fill=(255, 235, 150), width=2)
    return cutter.key_out(sheet)


@pytest.mark.parametrize("mauve", [(205, 120, 195), (120, 96, 112)], ids=["stage 0", "decayed"])
def test_a_lens_is_clear_glass_with_no_pink_left(mauve: tuple[int, int, int]) -> None:
    made = _spectacles(mauve)
    outside = made.copy()
    cutter.glass(made, [LENS])
    cracked = []
    for y in range(made.height):
        for x in range(made.width):
            red, green, blue, alpha = made.getpixel((x, y))
            if _inside(x, y):
                assert cutter.magenta(red, green, blue) <= LENS_MAGENTA
                assert ALPHA_LEAST <= alpha <= ALPHA_MOST
                if (red, green, blue) != glare.GLASS_TINT:
                    raise AssertionError("a lens holds a colour of the painting")
                if alpha > ALPHA_LEAST + 8:
                    cracked.append((x, y))
            elif not _inside(x, y, {"centre": LENS["centre"], "radii": [41.5, 31.5]}):
                assert made.getpixel((x, y)) == outside.getpixel((x, y))
    assert cracked, "the crack is kept as a little more alpha"
    assert all(abs(y - (40 + (x - 40) * 0.5)) < 5 for x, y in cracked)


def test_a_part_with_glass_is_cut_with_its_lenses_clear_at_both_stages() -> None:
    sizes = []
    for mauve in ((205, 120, 195), (120, 96, 112)):
        spec = {"box": [0, 0, 120, 100], "scale": 0.5, "iron": True, "glass": [LENS]}
        piece = cutter.cut([_spectacles(mauve)], spec)[0]
        sizes.append(piece.size)
        centre = piece.getpixel((piece.width // 2, piece.height // 2))
        assert centre[3] <= ALPHA_MOST
        assert cutter.magenta(*centre[:3]) <= LENS_MAGENTA
    assert sizes[0] == sizes[1]


def _wood(width: int = 300, height: int = 200) -> Image.Image:
    """Dim wood with a bright warm glare in its middle."""
    image = Image.new("RGB", (width, height), (120, 60, 20))
    draw = ImageDraw.Draw(image)
    draw.ellipse((100, -40, 200, 90), fill=(255, 220, 140))
    return image


TONE = {"box": [100, 0, 200, 80], "feather": 16, "knee": 100, "amount": 0.75}


def _luma(image: Image.Image, box: tuple[int, int, int, int]) -> list[float]:
    return sorted(glare._luma(pixel) for pixel in image.crop(box).getdata())


def test_a_glare_is_brought_down_and_wood_outside_the_feather_is_untouched() -> None:
    wood = _wood()
    made = glare.toned(wood, TONE)
    before, after = _luma(wood, (100, 0, 200, 80)), _luma(made, (100, 0, 200, 80))
    tenth = len(before) * 9 // 10
    assert after[tenth] < before[tenth] - 30
    assert after[-1] < before[-1] - 60
    reach = TONE["feather"]
    for y in range(wood.height):
        for x in range(wood.width):
            if x < 100 - reach or x >= 200 + reach or y >= 80 + reach:
                assert made.getpixel((x, y)) == wood.getpixel((x, y))
    # What was dim is left as it was, so wood under the knee keeps its grain.
    assert made.getpixel((20, 20)) == wood.getpixel((20, 20))


def test_a_glare_is_brought_down_to_the_wood_s_hue_and_not_to_olive() -> None:
    made = glare.toned(_wood(), TONE)
    red, green, blue = made.getpixel((150, 30))
    assert red > green > blue
    assert green < red * 0.75


def test_a_box_on_the_painting_s_edge_does_not_fade_there() -> None:
    flat = Image.new("RGB", (200, 100), (240, 200, 120))
    made = glare.toned(flat, {"box": [50, 0, 150, 60], "feather": 20, "knee": 100, "amount": 0.5})
    assert made.getpixel((100, 0)) == made.getpixel((100, 20))
    assert made.getpixel((100, 0)) != flat.getpixel((100, 0))


def test_a_feathered_copy_is_whole_inside_and_fades_to_its_edge() -> None:
    image = Image.new("RGBA", (100, 40), (200, 100, 50, 255))
    image.paste((10, 10, 10, 255), (60, 0, 100, 40))
    cutter.copy_patch(image, (60, 0), (10, 0, 50, 40), 8)
    assert image.getpixel((30, 20)) == (10, 10, 10, 255)
    assert image.getpixel((10, 20)) != (10, 10, 10, 255)
    assert image.getpixel((9, 20)) == (200, 100, 50, 255)
    assert image.getpixel((55, 20)) == (200, 100, 50, 255)


def _desk_data() -> dict:
    tone = {"box": [10, 0, 50, 20], "feather": 8, "knee": 100, "amount": 0.7}
    return {
        "prefix": "ui_table_",
        "rooms": [
            {"crop": [0, 0, 80, 30], "tone": tone, "from": {"top.png": "desk.png"}},
            {"crop": [40, 30, 80, 60], "from": {"side.png": "desk.png", "side2.png": "desk2.png"}},
        ],
        "sheets": {
            "parts/stages": {"suffix": "_s0", "a": "desk.png"},
            "parts": {"suffix": "", "a": "desk2.png"},
        },
        "parts": {
            "spec": {
                "sheet": "a",
                "box": [0, 0, 80, 60],
                "scale": 1.0,
                "glass": [{"centre": [30, 30], "radii": [10, 8]}],
            }
        },
    }


def _run(tmp_path: Path, name: str) -> Path:
    sheets = tmp_path / "sheets"
    sheets.mkdir(exist_ok=True)
    wood = Image.new("RGB", (80, 60), (110, 60, 20))
    wood.paste((255, 220, 140), (10, 0, 50, 20))
    wood.save(sheets / "desk.png")
    Image.new("RGB", (80, 60), (60, 30, 10)).save(sheets / "desk2.png")
    cutter.run(_desk_data(), sheets, tmp_path / name)
    return tmp_path / name


def test_several_crops_are_cut_each_from_its_painting_and_only_one_is_toned(tmp_path: Path) -> None:
    out = _run(tmp_path, "out")
    top, side = Image.open(out / "top.png"), Image.open(out / "side.png")
    assert top.size == (80, 30)
    assert side.size == (40, 30)
    assert Image.open(out / "side2.png").size == (40, 30)
    source = Image.open(tmp_path / "sheets" / "desk.png")
    assert side.tobytes() == source.crop((40, 30, 80, 60)).tobytes()
    assert top.tobytes() != source.crop((0, 0, 80, 30)).tobytes()


def test_the_same_painting_gives_identical_files_with_every_new_step(tmp_path: Path) -> None:
    first, second = _run(tmp_path, "first"), _run(tmp_path, "second")
    names = [path.relative_to(first).as_posix() for path in sorted(first.rglob("*.png"))]
    assert len(names) == 5
    _, mismatch, errors = filecmp.cmpfiles(first, second, names, shallow=False)
    assert not mismatch
    assert not errors


def test_a_single_crop_in_the_old_form_still_cuts(tmp_path: Path) -> None:
    data = _desk_data()
    data["rooms"] = {"crop": [0, 0, 40, 30], "from": {"one.png": "desk.png"}}
    sheets = tmp_path / "sheets"
    sheets.mkdir()
    Image.new("RGB", (80, 60), (110, 60, 20)).save(sheets / "desk.png")
    Image.new("RGB", (80, 60), KEY).save(sheets / "desk2.png")
    data["parts"] = {}
    cutter.run(data, sheets, tmp_path / "out")
    assert Image.open(tmp_path / "out" / "one.png").size == (40, 30)


def _table() -> dict:
    return json.loads((cutter.DATA_PATH.parent / "table_parts.json").read_text(encoding="utf-8"))


def test_every_table_part_is_one_size_at_both_stages() -> None:
    data = _table()
    clean, worn = "art/ui/table/stages", "art/ui/table"
    for part in data["parts"]:
        with (
            Image.open(ROOT / clean / f"ui_table_{part}_s0.png") as first,
            Image.open(ROOT / worn / f"ui_table_{part}.png") as second,
        ):
            assert first.size == second.size, part


def test_the_desk_pieces_are_one_size_at_every_stage_and_the_rack_lines_up() -> None:
    rows = []
    for name in ("desk_top", "desk_side", "desk_foot"):
        paths = [
            ROOT / "art/backdrops/stages" / f"{name}_s0.png",
            ROOT / "art/backdrops/stages" / f"{name}_s4.png",
            ROOT / "art/backdrops" / f"{name}.png",
        ]
        sizes = {Image.open(path).size for path in paths}
        assert len(sizes) == 1, name
    for path in (
        ROOT / "art/backdrops/stages/desk_top_s0.png",
        ROOT / "art/backdrops/stages/desk_top_s4.png",
        ROOT / "art/backdrops/desk_top.png",
    ):
        with Image.open(path) as image:
            column = [
                sum(image.convert("L").getpixel((x, y)) for x in range(200, 500, 6))
                for y in range(image.height)
            ]
        rows.append(max(range(10, 40), key=lambda y: abs(column[y + 1] - column[y - 1])))
    assert max(rows) - min(rows) <= 2
