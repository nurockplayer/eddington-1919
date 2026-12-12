"""Regression checks for the journal capture's leaf-back ink measurement."""

import struct
import subprocess
import tempfile
import zlib
from pathlib import Path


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


def _run_leaf_case(writing):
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
        if writing:
            # Ink below the former 184 px crop, surrounded by changed paper.
            for y in range(220, 231):
                for x in range(720, 782):
                    if x in range(720, 726) or y in range(220, 224) or x in range(752, 758):
                        _pixel(mid, x, y, (75, 69, 60))
        for locale in ("en", "zh_TW"):
            for state, pixels in (("closed", closed), ("act-iv", act), ("mid-turn", mid)):
                _png(directory / f"{locale}-{state}.png", pixels)
        result = subprocess.run([str(Path.home() / ".local/bin/python3"), str(MEASURE), str(directory)], cwd=ROOT,
                                capture_output=True, text=True)
        if result.returncode:
            raise AssertionError(result.stderr)
        return result.stdout


def main():
    blank = _run_leaf_case(False)
    assert "No dark ink pixels" in blank, "a blank leaf with a dark antialiased edge passed as written"
    written = _run_leaf_case(True)
    assert "glyphs present" in written, "writing below row 184 was not detected"


if __name__ == "__main__":
    main()
