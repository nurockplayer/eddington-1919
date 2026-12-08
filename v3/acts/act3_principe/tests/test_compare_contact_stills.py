from pathlib import Path

from PIL import Image
import pytest

import compare_contact_stills as checker


# A rise of 3.015 levels in 59 frames, then a dip within the drawdown limit.
FAST_RECOVERY = {
    606: 18.910,
    **{n: 19.228 + (21.925 - 19.228) * (n - 609) / (665 - 609) for n in range(610, 665)},
    665: 21.925,
    **{n: 21.900 + (32 - 21.900) * (n - 666) / (1140 - 666) for n in range(666, 1141)},
}


@pytest.mark.parametrize(
    ("changes", "expected_failure"),
    [
        ({}, None),
        ({602: 19.088}, None),
        ({601: 18.9575, 602: 19.088}, None),
        ({601: 18.9575, 602: 19.088, 604: 19.048, 605: 18.878},
         "c2-motion/0605.png (drawdown 0.170"),
        ({601: 18.9575, 602: 19.088, 603: 18.967, 604: 19.088, 605: 18.918},
         "c2-motion/0605.png (drawdown 0.170"),
        ({607: 18.911}, "c2-motion/0607.png (drawdown 0.170"),
        ({606: 18.851}, "c2-motion/0606.png (drawdown 0.180"),
        (FAST_RECOVERY, "c2-motion/0665.png (drawdown 0.000, frame rise 0.048, last second rise 3.015)"),
    ],
    ids=("accepted", "rebound", "near-flat-descent", "post-trough-drawdown",
         "second-rebound-drawdown", "new-minimum-dip", "early-drawdown", "fast-recovery"),
)
def test_c2_motion(monkeypatch, changes, expected_failure):
    # Sky-box means from the accepted #1056 capture, rounded to 0.001.
    sky = dict(enumerate(
        (18.939, 18.959, 19.033, 19.048, 18.924, 18.976,
         19.031, 19.081, 19.131, 19.178, 19.228), start=599
    ))
    sky.update(changes)

    def frame_at(path):
        frame = Image.new("RGB", (1, 1))
        frame.info["number"] = int(path.stem)
        return frame

    def measure(frame, box):
        number = frame.info["number"]
        after_contact = 19.228 + (32 - 19.228) * (number - 609) / (1140 - 609)
        level = sky.get(number, 19.049 if number < 599 else after_contact)
        return [level] * 3 if box == (800, 150, 300, 200) else [0] * 3

    monkeypatch.setattr(checker, "rgb", frame_at)
    monkeypatch.setattr(checker, "mean", measure)
    checks = {}
    checker.check_c2_motion(Path("capture"), checks, [])

    failures = [label for label, passed in checks.items() if not passed]
    if expected_failure is None:
        assert failures == []
    else:
        assert len(failures) == 1
        assert expected_failure in failures[0]


def test_protected_still_detects_a_shortened_roof_beside_removed_hardware():
    before = Image.new("RGB", (3, 1), (96, 88, 72))
    after = before.copy()
    after.putpixel((0, 0), (160, 172, 188))
    after.putpixel((1, 0), (160, 172, 188))
    old_mask = Image.new("RGB", (3, 1), "white")
    old_mask.putpixel((1, 0), (255, 0, 0))
    new_mask = old_mask.copy()
    new_mask.putpixel((0, 0), (0, 0, 0))
    new_mask.putpixel((1, 0), (0, 0, 0))

    assert checker.protected_changes(before, after, old_mask, new_mask, after, 0) == (0, 1, 1, 1, 116, 0, 0)


@pytest.mark.parametrize("clear_color", [(0, 0, 0), (13, 15, 20)])
def test_protected_still_rejects_clear_color_revealed_by_removed_hardware(clear_color):
    before = Image.new("RGB", (1, 1), (96, 88, 72))
    after = Image.new("RGB", (1, 1), clear_color)
    old_mask = Image.new("RGB", (1, 1), "red")
    new_mask = Image.new("RGB", (1, 1))

    assert checker.protected_changes(before, after, old_mask, new_mask, after, 0) == (0, 1, 0, 0, 0, 1, 0)


def test_protected_still_detects_a_wall_removed_behind_old_hardware():
    before = Image.new("RGB", (2, 1), (18, 20, 22))
    after = Image.new("RGB", (2, 1), (160, 172, 188))
    old_mask = Image.new("RGB", (2, 1), "red")
    new_mask = Image.new("RGB", (2, 1))
    revealed_reference = after.copy()
    revealed_reference.putpixel((0, 0), (96, 88, 72))

    assert checker.protected_changes(before, after, old_mask, new_mask, revealed_reference, 0) == (
        0, 2, 0, 0, 0, 0, 1
    )


def test_protected_still_respects_the_sea_allowance_outside_the_new_rig():
    before = Image.new("RGB", (4, 1))
    after = before.copy()
    for x, level in enumerate((80, 90, 1, 2)):
        after.putpixel((x, 0), (level, 0, 0))
    old_mask = Image.new("RGB", (4, 1))
    new_mask = old_mask.copy()
    old_mask.putpixel((0, 0), (255, 255, 255))
    new_mask.putpixel((1, 0), (255, 0, 0))

    assert checker.protected_changes(before, after, old_mask, new_mask, after, 1) == (1, 0, 3, 2, 80, 0, 0)


def test_protected_still_detects_recoloring_of_unchanged_foreground():
    before = Image.new("RGB", (1, 1))
    after = Image.new("RGB", (1, 1), (80, 0, 0))
    mask = Image.new("RGB", (1, 1), "white")

    assert checker.protected_changes(before, after, mask, mask, after, 0) == (0, 0, 1, 1, 80, 0, 0)


def test_protected_still_masks_overlapping_replacement_geometry():
    before = Image.new("RGB", (2, 1))
    after = Image.new("RGB", (2, 1), (80, 0, 0))
    mask = Image.new("RGB", (2, 1), "white")
    mask.putpixel((1, 0), (255, 0, 0))

    assert checker.protected_changes(before, after, mask, mask, after, 0) == (1, 0, 1, 1, 80, 0, 0)


@pytest.mark.parametrize("name", ["plate-changing", "plate-changing-totality"])
@pytest.mark.parametrize("panel, canvas, passed", [(40, 30, True), (30, 30, True), (20, 30, False)])
def test_plate_changing_luma(tmp_path, name, panel, canvas, passed):
    frame = Image.new("RGB", (1920, 1080), (canvas,) * 3)
    frame.paste((panel,) * 3, (290, 600, 470, 880))
    frame.save(tmp_path / f"{name}.png")
    checks = {}
    checker.check_plate_changing(tmp_path, checks)

    assert list(checks.values()) == [passed]


def test_receipt_listed_missing_plate_still_fails(tmp_path):
    checks = {}
    checker.check_plate_changing(tmp_path, checks, "plate-changing.png")

    assert list(checks.items()) == [("plate-changing.png missing from capture", False)]
