from pathlib import Path
import subprocess
import sys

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


def test_comparator_reads_attempt_receipt_with_separate_report(tmp_path):
    attempt = tmp_path / "attempt"
    baseline = tmp_path / "baseline"
    old_masks = tmp_path / "old-masks"
    new_masks = tmp_path / "new-masks"
    reveal_reference = tmp_path / "reveal-reference"
    attempt.mkdir()
    baseline.mkdir()
    old_masks.mkdir()
    new_masks.mkdir()
    reveal_reference.mkdir()
    receipt = attempt / "index.md"
    receipt.write_text("| Still |\n| --- |\n| `plate-changing.png` |\n", encoding="utf-8")

    # Paint only the sampled boxes; use identical before/after protected stills.
    for time, opening, bank, deck in (
        ("c2--150", (160, 160, 160), (30, 30, 30), (30, 30, 30)),
        ("c2--75", (157, 154, 146), (30, 30, 30), (30, 30, 30)),
        ("c2--20", (145, 143, 137), (30, 30, 30), (30, 30, 30)),
        ("c2--1", (46, 45, 43), (27, 28, 32), (16, 19, 22)),
        ("c2-+1", (60, 60, 60), (27, 28, 32), (30, 30, 30)),
        ("c2-+3", (100, 100, 100), (30, 30, 30), (30, 30, 30)),
        ("c2-+9", (146, 146, 146), (30, 30, 30), (30, 30, 30)),
        ("c3--0.2", (60, 60, 60), (30, 30, 30), (30, 30, 30)),
        ("c3-+0.2", (60, 60, 60), (30, 30, 30), (30, 30, 30)),
        ("c3-+2.0", (98, 97, 93), (64, 67, 74), (44, 48, 54)),
    ):
        frame = Image.new("RGB", (1920, 1080), bank)
        frame.paste(opening, (820, 884, 880, 898))
        frame.paste(deck, (60, 700, 210, 730))
        frame.save(attempt / f"contacts-{time}.png")

    frame = Image.new("RGB", (1920, 1080))
    plate = attempt / "plate-changing.png"
    for name in ("contacts-c2-before", "contacts-c2-at", "contacts-sea-c3--1",
                 "contacts-sea-c3-+0", "contacts-sea-c3-+1", plate.stem):
        frame.save(attempt / f"{name}.png")
    accepted_names = ("storm-daylight-wide", "c2-wide-+9", "c2-plus-09", "c3-wide--0.2",
                      "totality-wide", "totality-glance", "totality-late-wide", "totality-sea",
                      *(f"cloud-{view}-{cloud}" for view in ("wide", "glance")
                        for cloud in ("clear", "thin", "thick")))
    for name in accepted_names:
        Image.new("RGB", (1, 1)).save(baseline / f"{name}.png")
        capture_name = name.replace("-clear", "-thinnest")
        Image.new("RGB", (1, 1)).save(attempt / f"{capture_name}.png")
        old_mask_color = "white" if capture_name != name else "black"
        Image.new("RGB", (1, 1), old_mask_color).save(old_masks / f"{name}.png")
        if capture_name != name:
            Image.new("RGB", (1, 1), "black").save(old_masks / f"{capture_name}.png")
        new_mask_color = "white" if capture_name != name else "black"
        Image.new("RGB", (1, 1), new_mask_color).save(new_masks / f"{capture_name}.png")
        Image.new("RGB", (1, 1)).save(reveal_reference / f"{capture_name}.png")
    (new_masks / "eclipse-centres.txt").write_text("", encoding="utf-8")

    command = [sys.executable, checker.__file__, str(attempt), str(baseline),
               "--foreground-masks", str(old_masks), str(new_masks), str(reveal_reference)]
    complete = subprocess.run([*command, str(tmp_path / "complete.md")], capture_output=True, text=True)
    assert complete.returncode == 0, complete.stdout + complete.stderr
    report_text = (tmp_path / "complete.md").read_text(encoding="utf-8")
    assert "| cloud-wide-clear |" in report_text
    assert "| cloud-glance-clear |" in report_text

    plate.unlink()
    report = tmp_path / "missing.md"
    missing = subprocess.run([*command, str(report)], capture_output=True, text=True)
    assert missing.returncode == 1, missing.stdout + missing.stderr
    assert "FAIL · plate-changing.png missing from capture" in report.read_text(encoding="utf-8")
