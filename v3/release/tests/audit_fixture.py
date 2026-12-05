import json
import struct
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory


def png(width, height):
    return struct.pack(">8sI4sII5B", b"\x89PNG\r\n\x1a\n", 13, b"IHDR", width, height, 8, 2, 0, 0, 0)


def jpeg(width, height):
    # APP0 precedes a progressive SOF marker, as it can in a real JPEG.
    return b"\xff\xd8\xff\xe0\x00\x06JFIF\xff\xc2" + struct.pack(">HBHHB", 8, 8, height, width, 0)


def main():
    tool = Path(__file__).resolve().parents[1] / "tools" / "audit_v3_release.py"
    with TemporaryDirectory(prefix="edd-release-test-") as directory:
        root = Path(directory)
        module = root / "v3" / "dome"
        module.mkdir(parents=True)
        (module / "LICENSES.md").write_text("Synthetic test assets\n")
        (module / "edge.PNG").write_bytes(png(2048, 2048))
        (module / "edge.jpg").write_bytes(jpeg(2048, 1024))

        def git(*args):
            subprocess.run(["git", "-C", root, *args], check=True, capture_output=True)

        def commit():
            git("add", "v3")
            git("-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid",
                "-c", "commit.gpgsign=false", "commit", "-qm", "Fixture")

        def audit(expected):
            result = subprocess.run([sys.executable, tool, "--repo", root, "--output-dir", root],
                                    cwd=root, capture_output=True, text=True)
            assert result.returncode == expected, result.stdout + result.stderr
            report = json.loads((root / "audit_report.json").read_text())
            assert report["passed"] == (expected == 0), report
            assert ("PASS" if expected == 0 else "FAIL") in (root / "audit_report.md").read_text()
            return report

        git("init", "-q")
        commit()
        (module / "edge.PNG").write_bytes(png(2049, 2048))
        clean = audit(0)
        assert clean["texture_count"] == 2 and not clean["violations"], clean

        (module / "edge.jpg").write_bytes(jpeg(1024, 2049))
        (module / "LICENSES.md").unlink()
        cache = module / ".godot" / "cache.bin"
        cache.parent.mkdir()
        cache.write_bytes(b"\0")
        git("add", "-f", str(cache))
        commit()
        failed = audit(1)
        assert sorted(item["rule"] for item in failed["violations"]) == [
            "licenses", "texture_dimensions", "texture_dimensions", "tracked_cache",
        ], failed


if __name__ == "__main__":
    main()
