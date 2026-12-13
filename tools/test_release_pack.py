"""Exercise the REL-05 checker against an existing Linux release ZIP."""

import shutil
import subprocess
import sys
import zipfile
from pathlib import Path
from tempfile import TemporaryDirectory


ROOT = Path(__file__).resolve().parents[1]
LEDGER = Path("docs/ASSET_RIGHTS_V2.md")
PORTRAIT = Path("assets/art/portraits/kit_engraving.jpg")
RETIRED_PORTRAIT = Path("assets/art/portraits/kit_neutral.jpg")
OTHER_REPLACEMENTS = (
    Path("assets/art/depth/cambridge-front.png"),
    Path("assets/art/plates/sobral_square.jpg"),
)


def main(archive):
    subprocess.run(
        ["godot", "--headless", "--path", ROOT, "--script",
         ROOT / "tools/test_release_pack_paths.gd"],
        check=True,
    )
    with TemporaryDirectory() as tmp:
        scratch = Path(tmp)
        pack = scratch / "release.pck"
        subprocess.run(
            [sys.executable, "-I", ROOT / "tools/release_zip.py", "extract-pck", archive, pack],
            check=True,
        )

        def check(label, root, status, message, release=archive):
            result = subprocess.run(
                ["godot", "--headless", "--path", scratch, "--script",
                 ROOT / "tools/check_release_pack.gd", "--", pack, release, root],
                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
            )
            if result.returncode != status or message not in result.stdout:
                sys.exit(f"{label}: expected exit {status} and {message!r}\n{result.stdout}")
            print(f"{label}: PASS ({message})", flush=True)

        check("Current release", ROOT, 0, "REL-05 PASS")

        fixture = scratch / "expected"
        fixture.mkdir()
        (fixture / ".godot").symlink_to(ROOT / ".godot", target_is_directory=True)
        for source in (PORTRAIT, *OTHER_REPLACEMENTS):
            (fixture / source).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / source, fixture / source)
            (fixture / f"{source}.import").symlink_to(ROOT / f"{source}.import")

        ledger = (ROOT / LEDGER).read_text(encoding="utf-8")
        (fixture / LEDGER).parent.mkdir()
        (fixture / LEDGER).write_text(
            "".join(line for line in ledger.splitlines(keepends=True) if not line.startswith(f"| `{PORTRAIT}` |")),
            encoding="utf-8",
        )
        check("Missing rights row", fixture, 1, f"No cleared rights row for {PORTRAIT}")

        (fixture / LEDGER).write_text(ledger, encoding="utf-8")
        # Change the expected source while the package and its local import agree.
        shutil.copyfile(ROOT / OTHER_REPLACEMENTS[1], fixture / PORTRAIT)
        check("Stale replacement", fixture, 1, f"Stale or missing local import for REL-05 replacement: {PORTRAIT}")

        stale_archive = scratch / "stale-original.zip"
        shutil.copyfile(archive, stale_archive)
        with zipfile.ZipFile(stale_archive, "a") as release:
            release.write(ROOT / PORTRAIT, RETIRED_PORTRAIT.as_posix())
        check("Stale original", ROOT, 1,
              f"Retired Kit portrait shipped: {RETIRED_PORTRAIT.as_posix()}", stale_archive)


if __name__ == "__main__":
    _, archive = sys.argv
    main(Path(archive).resolve())
