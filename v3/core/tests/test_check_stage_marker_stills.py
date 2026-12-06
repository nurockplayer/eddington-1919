import sys

from PIL import Image
import pytest

import check_stage_marker_stills as checker


@pytest.mark.parametrize(
    "case, expected_exit", [("accepted", 0), ("too-bright", 1), ("too-neutral", 1)]
)
def test_s3_brightest_quarter_cutoff_ties(tmp_path, monkeypatch, capsys, case, expected_exit):
    reference = tmp_path / "reference"
    capture = tmp_path / "capture"
    reference.mkdir()
    capture.mkdir()
    baseline = Image.new("RGB", (1000, 544))
    face = Image.new("RGB", baseline.size, (100, 80, 70))
    face.paste((204, 160, 150), (0, 0, 1000, 70))
    face.paste((202, 160, 150), (0, 70, 1000, 182))
    eyepiece = "arm_length.png"
    hour_circle = "arm_length_01_hour_circle_focus.png"
    for name in (eyepiece, hour_circle):
        baseline.save(reference / name)
    face.save(capture / hour_circle)
    if case == "too-bright":
        # At +5.84%, the top 136 rows average 215.03. Taking all 182 rows
        # at or above the cutoff instead averages 214.77.
        face = face.point(lambda level: round(level * 1.0584))
    elif case == "too-neutral":
        face = Image.new("RGB", baseline.size, (130, 100, 90))
        face.paste((170, 170, 170), (0, 0, 200, 544))
        face.paste((150, 120, 100), (200, 0, 500, 544))
    face.save(capture / eyepiece)
    monkeypatch.setattr(sys, "argv", [checker.__file__, str(reference), str(capture)])

    assert checker.main() == expected_exit
    if case == "too-neutral":
        assert "brightest quarter 166.0 (150–215), R − B 10.0 (≥20), falloff 36.0" in capsys.readouterr().out
