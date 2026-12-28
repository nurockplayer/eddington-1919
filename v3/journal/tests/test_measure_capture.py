"""Regression checks for the journal capture's leaf-back ink measurement."""

import struct
import subprocess
import tempfile
import zlib
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[3]
MEASURE = ROOT / "v3/journal/measure_capture.py"
SIZE = (1920, 1080)


def _png(path, pixels):
    width, height = SIZE
    raw = b"".join(b"\0" + bytes(pixels[y * width * 3:(y + 1) * width * 3]) for y in range(height))

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
                    + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))


def _image():
    return bytearray([238, 234, 220] * (SIZE[0] * SIZE[1]))


def _pixel(image, x, y, rgb):
    offset = (y * SIZE[0] + x) * 3
    image[offset:offset + 3] = bytes(rgb)


def _run_leaf_case(writing, stationary_shift=False, thin_ink=False, touching_shadow_and_ribbon=False):
    with tempfile.TemporaryDirectory() as temp:
        directory = Path(temp)
        closed = _image()
        act = _image()
        mid = bytearray(act)
        # The turning leaf is a broad changed paper silhouette.
        for y in range(60, 401):
            for x in range(500, 1420):
                _pixel(mid, x, y, (220, 218, 208))
        # A dark antialiased leaf contour, with no writing.
        for x in range(500, 1420):
            _pixel(mid, x, 60, (92, 91, 86))
            _pixel(mid, x, 61, (171, 168, 156))
        if touching_shadow_and_ribbon:
            # The shadow shares the right edge; the shifted ribbon touches the bottom.
            for y in range(200, 401):
                for x in range(1420, 1450):
                    color = (130, 121, 110) if x in (1420, 1449) else (83, 77, 70)
                    _pixel(mid, x, y, color)
            for y in range(401, 460):
                for x in range(1100, 1116):
                    _pixel(act, x + 8, y, (65, 48, 38))
                    _pixel(mid, x, y, (65, 48, 38))
        if stationary_shift:
            # Dense fine text and a ribbon, each shifted one pixel in mid-turn.
            for y in range(260, 292):
                for x in range(120, 184):
                    color = (55, 50, 44) if (x + y) % 2 else (220, 218, 208)
                    _pixel(act, x, y, color)
                    _pixel(mid, x + 1, y, color)
            for y in range(900, 928):
                for x in range(1690, 1818):
                    color = (65, 48, 38) if (x + y) % 2 else (196, 181, 161)
                    _pixel(act, x, y, color)
                    _pixel(mid, x + 1, y, color)
        if writing:
            # Ink below the former 184 px crop, surrounded by changed paper.
            for y in range(220, 231):
                for x in range(720, 782):
                    if x in range(720, 726) or y in range(220, 224) or x in range(752, 758):
                        _pixel(mid, x, y, (75, 69, 60))
        if thin_ink and touching_shadow_and_ribbon:
            # A thin stroke reaches the bottom edge of the paper.
            for y in range(380, 401):
                _pixel(mid, 1000, y, (72, 68, 61))
                _pixel(mid, 1001, y, (88, 83, 76))
        elif thin_ink:
            # One-pixel antialiased strokes on the turning leaf.
            for y in range(220, 242):
                _pixel(mid, 820 + y % 3, y, (72, 68, 61))
                _pixel(mid, 850 + y % 3, y, (88, 83, 76))
        for locale in ("en", "zh_TW"):
            for state, pixels in (("closed", closed), ("act-iv", act), ("mid-turn", mid)):
                _png(directory / f"{locale}-{state}.png", pixels)
        result = subprocess.run([str(Path.home() / ".local/bin/python3"), str(MEASURE), str(directory)], cwd=ROOT,
                                capture_output=True, text=True)
        if result.returncode:
            raise AssertionError(result.stderr)
        return result.stdout


def test_blank_antialiased_leaf_has_no_glyphs():
    blank = _run_leaf_case(False)
    assert "No dark ink pixels" in blank, "a blank leaf with a dark antialiased edge passed as written"


def test_writing_below_old_crop_is_detected():
    written = _run_leaf_case(True)
    assert "glyphs present" in written, "writing below row 184 was not detected"


def test_stationary_text_and_ribbon_do_not_count_as_leaf_ink():
    shifted_stationary = _run_leaf_case(False, stationary_shift=True)
    assert "No dark ink pixels" in shifted_stationary, "stationary page text or ribbon counted as leaf ink"


def test_thin_antialiased_leaf_ink_is_detected():
    thin_ink = _run_leaf_case(False, thin_ink=True)
    assert "glyphs present" in thin_ink, "thin antialiased leaf ink was dropped"


def test_touching_shadow_and_ribbon_do_not_count_as_leaf_ink():
    blank = _run_leaf_case(False, touching_shadow_and_ribbon=True)
    assert blank.count("No dark ink pixels") == 2, blank
    written = _run_leaf_case(False, thin_ink=True, touching_shadow_and_ribbon=True)
    assert written.count("glyphs present") == 2, written


def test_shaded_curl_ink_in_archived_capture_is_detected(tmp_path):
    # Lossless native-pixel crops from attempt 0xzfyqr4, box (925, 0, 1150, 971).
    fixtures = Path(__file__).with_name("fixtures")
    for state in ("act-iv", "mid-turn"):
        frame = Image.new("RGB", SIZE, (14, 15, 21))
        with Image.open(fixtures / f"0xzfyqr4-zh_TW-{state}.webp") as crop:
            frame.paste(crop, (925, 0))
        for locale in ("en", "zh_TW"):
            frame.save(tmp_path / f"{locale}-{state}.png")
            if state == "act-iv":
                frame.save(tmp_path / f"{locale}-closed.png")

    result = subprocess.run([str(Path.home() / ".local/bin/python3"), str(MEASURE), str(tmp_path)], cwd=ROOT,
                            capture_output=True, text=True, check=True)
    leaf = next(line for line in result.stdout.splitlines() if line.startswith("| zh_TW | mid-turn | Leaf back |"))
    assert "glyphs present" in leaf, leaf


def test_settled_page_serif_does_not_count_as_leaf_ink(tmp_path):
    # Lossless native-pixel crops from attempt xewvd0lf, box (925, 0, 1075, 370).
    fixtures = Path(__file__).with_name("fixtures")
    for locale in ("en", "zh_TW"):
        for state in ("act-iv", "mid-turn"):
            frame = Image.new("RGB", SIZE, (14, 15, 21))
            with Image.open(fixtures / f"xewvd0lf-{locale}-{state}.webp") as crop:
                frame.paste(crop, (925, 0))
            frame.save(tmp_path / f"{locale}-{state}.png")
            if state == "act-iv":
                frame.save(tmp_path / f"{locale}-closed.png")

    result = subprocess.run([str(Path.home() / ".local/bin/python3"), str(MEASURE), str(tmp_path)], cwd=ROOT,
                            capture_output=True, text=True, check=True)
    assert result.stdout.count("No dark ink pixels") == 2, result.stdout


def test_stationary_binding_does_not_count_as_leaf_ink(tmp_path):
    # Lossless native-pixel crops from attempt bzfj8d68, box (950, 0, 1075, 325).
    fixtures = Path(__file__).with_name("fixtures")
    for state in ("act-iv", "mid-turn"):
        frame = Image.new("RGB", SIZE, (14, 15, 21))
        with Image.open(fixtures / f"bzfj8d68-en-{state}.webp") as crop:
            frame.paste(crop, (950, 0))
        for locale in ("en", "zh_TW"):
            frame.save(tmp_path / f"{locale}-{state}.png")
            if state == "act-iv":
                frame.save(tmp_path / f"{locale}-closed.png")

    result = subprocess.run([str(Path.home() / ".local/bin/python3"), str(MEASURE), str(tmp_path)], cwd=ROOT,
                            capture_output=True, text=True, check=True)
    leaf = next(line for line in result.stdout.splitlines() if line.startswith("| en | mid-turn | Leaf back |"))
    assert "No dark ink pixels" in leaf, leaf


def main():
    for check in (test_blank_antialiased_leaf_has_no_glyphs,
                  test_writing_below_old_crop_is_detected,
                  test_stationary_text_and_ribbon_do_not_count_as_leaf_ink,
                  test_thin_antialiased_leaf_ink_is_detected,
                  test_touching_shadow_and_ribbon_do_not_count_as_leaf_ink):
        check()


if __name__ == "__main__":
    main()


def test_missing_leaf_is_reported_not_crashed():
    with tempfile.TemporaryDirectory() as temp:
        directory = Path(temp)
        for locale in ("en", "zh_TW"):
            for state in ("closed", "act-iv", "mid-turn"):
                _png(directory / f"{locale}-{state}.png", _image())
        result = subprocess.run([str(Path.home() / ".local/bin/python3"), str(MEASURE), str(directory)], cwd=ROOT,
                                capture_output=True, text=True)
        assert result.returncode == 0, result.stderr
        assert "leaf not found" in result.stdout
