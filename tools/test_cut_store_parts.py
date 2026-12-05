"""Proves the store's cutter: no fringe, one size for both versions, calm grounds, no drift."""

import filecmp
import json
from pathlib import Path

import pytest
from PIL import Image

import cut_store_parts as cutter

ROOT = Path(cutter.__file__).resolve().parent.parent
KEY = (250, 2, 251)
ROSE = (190, 92, 104)
PLUM = (96, 50, 92)
# A visible pixel this magenta would read as a pink fringe. A faded rose is under 20.
FRINGE = 70
# A dark pixel this magenta, or a dark dull red with blue this near its green, reads as a
# mauve cast; a few pixels of a resized edge do not.
CAST = 12
MAUVE = 0.85
FEW = 12


def _sheet(shift: int = 0) -> Image.Image:
    """A rose disc with a plum middle on the key, its edge mixed with the key."""
    big = Image.new("RGB", (400, 400), KEY)
    pixels = big.load()
    for y in range(400):
        for x in range(400):
            far = ((x - 200) ** 2 + (y - 200) ** 2) ** 0.5
            if far < 60:
                pixels[x, y] = PLUM
            elif far < 120 + shift:
                pixels[x, y] = ROSE
    return big.resize((100, 100), Image.Resampling.LANCZOS)


def _data() -> dict:
    part = {"sheet": "a", "box": [10, 10, 90, 90], "scale": 0.5, "rose": True}
    return {
        "rooms": {"crop": [10, 10, 90, 80], "from": {"room.png": "a.png"}},
        "sheets": {
            "parts/stages": {"suffix": "_s0", "a": "a.png"},
            "parts": {"suffix": "", "a": "b.png"},
        },
        "parts": {"disc": part},
    }


def _cut(tmp_path: Path, name: str) -> Path:
    sheets = tmp_path / "sheets"
    sheets.mkdir(exist_ok=True)
    _sheet().save(sheets / "a.png")
    _sheet(8).save(sheets / "b.png")
    cutter.run(_data(), sheets, tmp_path / name)
    return tmp_path / name


def _fringe(path: Path) -> list[tuple[int, int, int, int]]:
    with Image.open(path) as image:
        pixels = image.convert("RGBA").getdata()
    return [pixel for pixel in pixels if pixel[3] > 0 and cutter.magenta(*pixel[:3]) > FRINGE]


def _cast(path: Path) -> list[tuple[int, int, int, int]]:
    """The dark pixels of a part that lean magenta or mauve."""
    with Image.open(path) as image:
        pixels = image.convert("RGBA").getdata()
    return [
        pixel
        for pixel in pixels
        if pixel[3] > 127
        and (
            (max(pixel[:3]) < 130 and cutter.magenta(*pixel[:3]) > CAST)
            or (cutter.is_maroon(*pixel[:3]) and pixel[2] > pixel[1] * MAUVE and pixel[1] > 20)
        )
    ]


def test_the_key_leaves_no_fringe_and_a_rose_and_a_plum_stay() -> None:
    made = cutter.key_out(_sheet())
    assert made.getpixel((2, 2))[3] == 0
    assert made.getpixel((50, 50)) == (*PLUM, 255)
    assert made.getpixel((50, 28)) == (*ROSE, 255)
    for red, green, blue, alpha in made.getdata():
        if alpha:
            assert cutter.magenta(red, green, blue) <= FRINGE


def test_both_versions_of_a_part_are_one_size_with_clear_edges(tmp_path: Path) -> None:
    out = _cut(tmp_path, "out")
    clean = Image.open(out / "parts/stages/ui_store_disc_s0.png")
    worn = Image.open(out / "parts/ui_store_disc.png")
    assert clean.size == worn.size
    for image in (clean, worn):
        box = image.getchannel("A").point(lambda value: 255 if value > 127 else 0).getbbox()
        assert box[0] >= cutter.CLEAR and box[1] >= cutter.CLEAR
        assert box[2] <= image.width - cutter.CLEAR and box[3] <= image.height - cutter.CLEAR


def test_the_same_sheets_give_identical_files(tmp_path: Path) -> None:
    first, second = _cut(tmp_path, "first"), _cut(tmp_path, "second")
    names = [path.relative_to(first).as_posix() for path in sorted(first.rglob("*.png"))]
    assert len(names) == 3
    _, mismatch, errors = filecmp.cmpfiles(first, second, names, shallow=False)
    assert not mismatch
    assert not errors


def test_a_calmed_ground_keeps_its_colour_and_loses_its_blotches() -> None:
    image = Image.new("RGBA", (80, 80), (110, 130, 60, 255))
    for x in range(30, 44):
        for y in range(30, 44):
            image.putpixel((x, y), (220, 180, 120, 255))
    cutter.calm(image, {"box": [10, 10, 70, 70], "keep": 0.2, "feather": 6})
    blot = image.getpixel((37, 37))
    assert blot[0] < 140
    assert image.getpixel((20, 60))[:3] == (110, 130, 60)


def test_a_ground_too_dark_for_ink_is_tinted_and_its_edge_is_not() -> None:
    image = Image.new("RGBA", (80, 80), (60, 70, 30, 255))
    quiet = {"box": [0, 0, 80, 80], "keep": 0.0, "feather": 10, "tint": "b4c27c", "share": 0.5}
    cutter.calm(image, quiet)
    assert image.getpixel((40, 40))[:3] == (120, 132, 77)
    assert image.getpixel((0, 40))[0] < 64


def test_the_bleed_in_the_dark_is_warmed_and_a_meant_rose_is_not() -> None:
    sheet = cutter.key_out(_sheet())
    spec = {"box": [10, 10, 90, 90], "scale": 1.0}
    red, green, blue, _ = cutter.cut([sheet], spec)[0].getpixel((31, 31))
    assert red >= green > blue
    kept = cutter.cut([sheet], {**spec, "rose": True})[0]
    assert kept.getpixel((31, 31)) == (*PLUM, 255)
    assert cutter.warmed((190, 40, 30, 255)) == (190, 40, 30, 255)
    assert cutter.warmed((100, 100, 104, 255)) == (100, 100, 104, 255)
    maroon = cutter.warmed((118, 61, 55, 255))
    assert maroon[2] < maroon[1] * 0.7


def test_a_box_of_nothing_but_the_key_is_refused() -> None:
    sheet = cutter.key_out(Image.new("RGB", (40, 40), KEY))
    with pytest.raises(ValueError):
        cutter.cut([sheet], {"box": [0, 0, 40, 40], "scale": 1.0})


@pytest.mark.parametrize("data_file", ["store_parts.json", "title_parts.json", "table_parts.json"])
def test_every_committed_part_is_declared_and_has_no_fringe(data_file: str) -> None:
    data = json.loads((cutter.DATA_PATH.parent / data_file).read_text(encoding="utf-8"))
    prefix = data.get("prefix", cutter.PREFIX)
    painted = set()
    for spec in data.get("paintings", {}).values():
        for target, source in spec["from"].items():
            painted.add(Path(target))
            if "lit" in source:
                painted.add(Path(source["lit"]["to"]))
    for folder, version in data["sheets"].items():
        wanted = set()
        for part in data["parts"]:
            wanted.add(f"{prefix}{part}{version['suffix']}.png")
        states = {path.name for path in painted if path.parent == Path(folder)}
        paths = {path.name: path for path in (ROOT / folder).glob("*.png")}
        assert set(paths) == wanted | states
        for path in paths.values():
            if path.name in states:
                continue
            name = path.stem.removesuffix(version["suffix"]).removeprefix(prefix)
            assert not _fringe(path), path
            if not data["parts"][name].get("rose", False):
                cast = _cast(path)
                assert len(cast) <= FEW, (path, len(cast), cast[:3])


def _painted() -> tuple[Image.Image, dict]:
    """An edit of a crop, twice the crop's size, and where its thing lies on the painting."""
    edit = Image.new("RGB", (80, 60), (200, 40, 30))
    edit.paste((250, 200, 60), (20, 10, 60, 50))
    spec = {
        "crop": [100, 50, 140, 80],
        "outline": [[110, 55], [130, 55], [130, 75], [110, 75]],
        "inset": 2,
        "feather": 1,
    }
    return edit, spec


def test_a_painted_state_is_cut_by_its_outline_to_the_box_that_holds_it() -> None:
    edit, spec = _painted()
    state = cutter.painted_state(edit, spec, (0, 0))
    assert state.size == (20, 20)
    # Whole in its middle and the edit's own colour there; clear at the edge its outline
    # starts from, and faint at the far one, which the outline's last pixel lies just past.
    assert state.getpixel((10, 10)) == (250, 200, 60, 255)
    for edge in [(0, 10), (10, 0), (0, 0)]:
        assert state.getpixel(edge)[3] == 0, edge
    for edge in [(19, 10), (10, 19)]:
        assert state.getpixel(edge)[3] < 128, edge
    alphas = {pixel[3] for pixel in state.getdata()}
    assert any(0 < alpha < 255 for alpha in alphas)
    assert state.tobytes() == cutter.painted_state(edit, spec, (0, 0)).tobytes()


def test_a_state_with_a_part_torn_off_is_clear_there_and_keeps_its_box() -> None:
    edit, spec = _painted()
    whole = cutter.painted_state(edit, spec, (0, 0))
    # Its right side is torn off, by an outline in the painting's pixels.
    torn = cutter.painted_state(edit, spec, (0, 0), [[122, 50], [140, 50], [140, 80], [122, 80]])
    assert torn.size == whole.size
    assert whole.getpixel((15, 10))[3] == 255
    assert torn.getpixel((15, 10))[3] == 0
    assert torn.getpixel((5, 10)) == whole.getpixel((5, 10))


def test_an_edit_that_came_back_off_its_crop_is_moved_first() -> None:
    edit, spec = _painted()
    # The same edit, drawn three pixels left and two up of where its crop has the thing.
    moved = Image.new("RGB", edit.size, (200, 40, 30))
    moved.paste(edit.crop((6, 4, 80, 60)), (0, 0))
    off = cutter.painted_state(moved, spec, (0, 0))
    back = cutter.painted_state(moved, spec, (3, 2))
    straight = cutter.painted_state(edit, spec, (0, 0))
    assert back.crop((2, 2, 16, 16)).tobytes() == straight.crop((2, 2, 16, 16)).tobytes()
    assert off.crop((2, 2, 18, 18)).tobytes() != straight.crop((2, 2, 18, 18)).tobytes()


def test_the_title_data_cuts_its_painted_states(tmp_path: Path) -> None:
    sheets = tmp_path / "sheets"
    sheets.mkdir()
    _sheet().save(sheets / "a.png")
    _sheet(8).save(sheets / "b.png")
    edit, spec = _painted()
    edit.save(sheets / "lit.png")
    spec["from"] = {
        "parts/lit.png": {"file": "lit.png"},
        "parts/lit_off.png": {"file": "lit.png", "shift": [1, 0]},
    }
    cutter.run({**_data(), "paintings": {"thing": spec}}, sheets, tmp_path / "out")
    with Image.open(tmp_path / "out/parts/lit.png") as lit:
        assert lit.size == (20, 20)
        assert lit.mode == "RGBA"
    assert (tmp_path / "out/parts/lit_off.png").exists()


def test_inked_keeps_only_what_an_edit_darkened() -> None:
    ground = (220, 200, 160)
    under = Image.new("RGB", (20, 20), ground)
    # An edit redraws everything a little, letters a heavy stroke and a thin one.
    state = Image.new("RGBA", (20, 20), (222, 198, 161, 255))
    state.paste((40, 25, 18, 255), (5, 5, 15, 15))
    state.paste((130, 115, 92, 255), (15, 5, 18, 15))
    state.putpixel((10, 10), (40, 25, 18, 128))
    ink = cutter.inked(state, under)
    assert ink.getpixel((2, 2)) == (0, 0, 0, 0)
    assert ink.getpixel((7, 7)) == (40, 25, 18, 255)
    # The state's own soft edge is the ink's too.
    assert ink.getpixel((10, 10)) == (40, 25, 18, 128)
    red, green, blue, alpha = ink.getpixel((16, 10))
    assert 0 < alpha < 255
    # Laid over the painting, thin ink gives the edit's own colour again.
    share = alpha / 255
    for seen, was, got in zip((130, 115, 92), ground, (red, green, blue), strict=True):
        assert abs(was * (1 - share) + got * share - seen) <= 2
    assert ink.tobytes() == cutter.inked(state, under).tobytes()


def test_paint_lighter_than_its_ground_is_lifted_with_its_shadow() -> None:
    ground = (230, 20, 12)
    under = Image.new("RGB", (30, 20), ground)
    # An edit redraws the cloth a little, and letters gold with a dark shadow beside it.
    state = Image.new("RGBA", (30, 20), (224, 26, 16, 255))
    state.paste((250, 190, 60, 255), (5, 5, 15, 15))
    state.paste((110, 14, 10, 255), (15, 5, 18, 15))
    state.paste((240, 70, 26, 255), (20, 5, 24, 15))
    paint = cutter.painted_over(state, under)
    assert paint.getpixel((2, 2)) == (0, 0, 0, 0)
    assert paint.getpixel((10, 10)) == (250, 190, 60, 255)
    assert paint.getpixel((16, 10)) == (110, 14, 10, 255)
    # Thin paint: laid over the ground it gives the edit's colour again.
    red, green, blue, alpha = paint.getpixel((22, 10))
    assert 0 < alpha < 255
    share = alpha / 255
    for seen, was, got in zip((240, 70, 26), ground, (red, green, blue), strict=True):
        assert abs(was * (1 - share) + got * share - seen) <= 3
    assert paint.tobytes() == cutter.painted_over(state, under).tobytes()


def test_paint_is_lifted_and_never_past_white() -> None:
    paint = Image.new("RGBA", (4, 4), (200, 150, 40, 128))
    lifted = cutter.lightened(paint, 1.4)
    assert lifted.getpixel((1, 1)) == (255, 210, 56, 128)
    assert cutter.lightened(paint, 1.0).tobytes() == paint.tobytes()
    # One number for each of red, green and blue warms or cools the paint as it lifts it.
    assert cutter.lightened(paint, [1.4, 1.2, 1.0]).getpixel((1, 1)) == (255, 180, 40, 128)
    assert cutter.lightened(paint, [1.4, 1.4, 1.4]).tobytes() == lifted.tobytes()


def test_only_ink_joined_to_a_heavy_stroke_is_kept() -> None:
    ink = Image.new("RGBA", (40, 30), (0, 0, 0, 0))
    ink.paste((40, 25, 18, 255), (5, 5, 20, 15))  # a heavy stroke
    ink.paste((40, 25, 18, 90), (11, 15, 13, 27))  # a thin run down from it
    ink.paste((40, 25, 18, 120), (28, 4, 38, 6))  # a faint line apart from it: a fold
    ink.paste((40, 25, 18, 255), (30, 20, 33, 23))  # a strong speck, too small to be a stroke
    kept = cutter.joined(ink)
    assert kept.getpixel((10, 10))[3] == 255
    assert kept.getpixel((12, 25))[3] == 90
    assert kept.getpixel((33, 5))[3] == 0
    assert kept.getpixel((31, 21))[3] == 0
    assert kept.tobytes() == cutter.joined(ink).tobytes()


def test_moved_ink_is_cut_to_its_thing_again() -> None:
    ink = Image.new("RGBA", (20, 20), (0, 0, 0, 0))
    ink.paste((40, 25, 18, 255), (4, 12, 16, 20))
    edge = Image.new("L", (20, 20), 0)
    edge.paste(255, (2, 2, 18, 18))
    up = cutter.moved(ink, (0, -6), edge)
    assert up.getpixel((10, 8)) == (40, 25, 18, 255)
    assert up.getpixel((10, 15))[3] == 0
    # Moved the other way it would leave its thing, and is cut where the thing ends.
    down = cutter.moved(ink, (0, 4), edge)
    assert down.getpixel((10, 17))[3] == 255
    assert down.getpixel((10, 19))[3] == 0
    whole = Image.new("L", (20, 20), 255)
    assert cutter.moved(ink, (0, 0), whole).tobytes() == ink.tobytes()
    # Drawn at half its size about the picture's middle: a stroke at the foot comes in.
    small = cutter.moved(ink, (0, 0), whole, 0.5)
    assert small.getpixel((10, 13))[3] > 200
    assert small.getpixel((10, 18))[3] == 0
    assert small.getpixel((5, 13))[3] == 0


def test_a_lit_state_keeps_the_folds_of_the_painting_under_it() -> None:
    under = Image.new("RGB", (60, 40), (220, 200, 160))
    under.paste((150, 130, 100), (28, 0, 31, 40))  # a fold, darker than the cloth beside it
    state = Image.new("RGBA", (60, 40), (250, 240, 200, 255))
    state.putpixel((5, 5), (250, 240, 200, 0))
    lit = cutter.shaded(state, under, 1.0)
    # Plain cloth is left as the state has it, and the fold comes through, darker.
    assert lit.getpixel((10, 20)) == (250, 240, 200, 255)
    fold = lit.getpixel((29, 20))
    assert fold[0] < 200 and fold[3] == 255
    half = cutter.shaded(state, under, 0.5).getpixel((29, 20))
    assert fold[0] < half[0] < 250
    assert cutter.shaded(state, under, 0.0).getpixel((29, 20)) == (250, 240, 200, 255)
    assert lit.getpixel((5, 5))[3] == 0
    assert lit.tobytes() == cutter.shaded(state, under, 1.0).tobytes()
    # Lifted, the whole state is lighter, and never past white.
    dim = Image.new("RGBA", (60, 40), (200, 180, 120, 255))
    assert cutter.shaded(dim, under, 0.0, 1.2).getpixel((10, 20)) == (240, 216, 144, 255)
    assert cutter.shaded(state, under, 0.0, 1.2).getpixel((10, 20)) == (255, 255, 240, 255)


def test_a_weave_is_drawn_through_ink_where_the_cloth_is_lighter() -> None:
    # A lit cloth of dark threads every fourth column, and ink over the whole of it.
    cloth = Image.new("RGB", (40, 20), (240, 230, 190))
    for x in range(0, 40, 4):
        cloth.paste((190, 180, 140), (x, 0, x + 1, 20))
    ink = Image.new("RGBA", (40, 20), (40, 25, 18, 255))
    ink.paste((0, 0, 0, 0), (0, 0, 40, 4))
    through = cutter.threaded(ink, cloth, 0.5)
    on_thread = through.getpixel((20, 10))[3]
    in_gap = through.getpixel((22, 10))[3]
    assert on_thread == 255
    assert 120 <= in_gap < on_thread
    assert through.getpixel((22, 10))[:3] == (40, 25, 18)
    assert through.getpixel((22, 2))[3] == 0
    assert cutter.threaded(ink, cloth, 0.0).tobytes() == ink.tobytes()
    assert through.tobytes() == cutter.threaded(ink, cloth, 0.5).tobytes()


def test_lettering_is_cut_as_ink_over_the_painting_it_edited(tmp_path: Path) -> None:
    sheets = tmp_path / "sheets"
    sheets.mkdir()
    _sheet().save(sheets / "a.png")
    _sheet(8).save(sheets / "b.png")
    out = tmp_path / "out"
    out.mkdir()
    plate = Image.new("RGB", (200, 120), (220, 200, 160))
    plate.save(out / "plate.png")
    # An edit of the crop at twice its size: the same ground, with a dark stroke on the thing.
    edit = Image.new("RGB", (80, 60), (220, 200, 160))
    edit.paste((40, 25, 18), (30, 20, 50, 40))
    edit.save(sheets / "words.png")
    _, spec = _painted()
    spec["from"] = {"parts/words.png": {"file": "words.png", "ink_over": "plate.png"}}
    cutter.run({**_data(), "paintings": {"thing": spec}}, sheets, out)
    with Image.open(out / "parts/words.png") as words:
        assert words.size == (20, 20)
        assert words.getpixel((10, 10)) == (40, 25, 18, 255)
        assert words.getpixel((3, 10))[3] == 0


def test_a_data_file_names_its_parts_by_its_prefix(tmp_path: Path) -> None:
    sheets = tmp_path / "sheets"
    sheets.mkdir()
    _sheet().save(sheets / "a.png")
    _sheet(8).save(sheets / "b.png")
    cutter.run({**_data(), "prefix": "ui_title_"}, sheets, tmp_path / "out")
    assert (tmp_path / "out/parts/ui_title_disc.png").exists()
    assert not (tmp_path / "out/parts/ui_store_disc.png").exists()


def test_a_lit_state_keeps_the_painting_under_it_lifted() -> None:
    under = Image.new("RGB", (60, 40), (200, 180, 150))
    under.paste((100, 90, 80), (28, 0, 31, 40))  # a fold
    state = Image.new("RGBA", (60, 40), (240, 240, 240, 255))
    state.putpixel((5, 5), (240, 240, 240, 0))
    # At no share the state is the edit, and at a full share the painting lifted.
    assert cutter.kept(state, under, 0.0, 1.2).getpixel((10, 20)) == (240, 240, 240, 255)
    assert cutter.kept(state, under, 1.0, 1.2).getpixel((10, 20)) == (240, 216, 180, 255)
    assert cutter.kept(state, under, 1.0, 1.2).getpixel((29, 20)) == (120, 108, 96, 255)
    # Between them it is both: the painting's fold shows through the edit's flat light.
    half = cutter.kept(state, under, 0.5, 1.2)
    assert half.getpixel((10, 20)) == (240, 228, 210, 255)
    assert half.getpixel((29, 20))[0] < half.getpixel((10, 20))[0] - 40
    # Lifted never past white, cut as the state is cut, and the same every time.
    assert cutter.kept(state, under, 1.0, 2.0).getpixel((10, 20)) == (255, 255, 255, 255)
    assert half.getpixel((5, 5))[3] == 0
    assert half.tobytes() == cutter.kept(state, under, 0.5, 1.2).tobytes()


def test_ink_that_ran_toward_the_edge_ends_clear_of_it() -> None:
    ink = Image.new("RGBA", (60, 60), (0, 0, 0, 0))
    ink.paste((40, 25, 18, 255), (22, 22, 40, 30))  # a letter's body, well inside
    ink.paste((40, 25, 18, 255), (28, 30, 32, 58))  # a run of paint down to the hem
    edge = Image.new("L", (60, 60), 0)
    edge.paste(255, (2, 2, 58, 58))
    made = cutter.kept_clear(ink, edge, 8, 6)
    # The body is as it was, and the run is whole near it.
    assert made.getpixel((30, 26)) == (40, 25, 18, 255)
    assert made.getpixel((22, 22)) == (40, 25, 18, 255)
    assert made.getpixel((30, 36))[3] == 255
    # Within 8 px of the hem there is none of it, and before that it thins.
    for y in range(50, 58):
        assert made.getpixel((30, y))[3] == 0
    assert 0 < made.getpixel((30, 46))[3] < 255
    assert made.getpixel((30, 44))[3] >= made.getpixel((30, 46))[3] >= made.getpixel((30, 48))[3]
    # Its colour is its own, and it is the same every time.
    assert made.getpixel((30, 46))[:3] == (40, 25, 18)
    assert made.tobytes() == cutter.kept_clear(ink, edge, 8, 6).tobytes()
