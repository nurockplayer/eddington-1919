#!/usr/bin/env python3
"""Audit committed v3 assets and write audit_report.json and audit_report.md."""

import argparse
import json
import os
import struct
import subprocess
from collections import defaultdict
from pathlib import Path, PurePosixPath

MAX_DIMENSION = 2048
MAX_MODULE_BYTES = 40_000_000
TEXTURES = {".png", ".jpg", ".jpeg"}
LICENSED_ASSETS = TEXTURES | {".glb", ".wav", ".ogg"}
BINARY_EXTENSIONS = LICENSED_ASSETS | {".bin", ".blend", ".dds", ".exr", ".pck", ".webp", ".zip"}
JPEG_SIZE_MARKERS = b"\xc0\xc1\xc2\xc3\xc5\xc6\xc7\xc9\xca\xcb\xcd\xce\xcf"


def image_dimensions(stream, suffix):
    if suffix == ".png":
        if stream.read(16) != b"\x89PNG\r\n\x1a\n\x00\x00\x00\x0dIHDR":
            raise ValueError("Missing PNG signature or IHDR")
        return struct.unpack(">II", stream.read(8))

    if stream.read(2) != b"\xff\xd8":
        raise ValueError("Missing JPEG signature")
    while stream.read(1) == b"\xff":
        marker = stream.read(1)
        while marker == b"\xff":
            marker = stream.read(1)
        if marker in (b"", b"\x00", b"\xd9", b"\xda"):
            break
        length, = struct.unpack(">H", stream.read(2))
        if length < 2:
            raise ValueError("Invalid JPEG segment length")
        segment = stream.read(length - 2)
        if len(segment) != length - 2:
            raise ValueError("Truncated JPEG segment")
        if marker in JPEG_SIZE_MARKERS:
            height, width = struct.unpack(">HH", segment[1:5])
            return width, height
    raise ValueError("Missing JPEG frame header")


def audit(repo):
    tree = subprocess.check_output(["git", "-C", repo, "ls-tree", "--full-tree", "-rlz", "HEAD"])
    violations = []
    files = {}
    license_files = set()
    for entry in tree.split(b"\0")[:-1]:
        metadata, filename = entry.split(b"\t", 1)
        mode, kind, oid, size = metadata.split()
        path = PurePosixPath(os.fsdecode(filename))
        if ".godot" in path.parts:
            violations.append({"rule": "tracked_cache", "path": str(path), "detail": "Committed Godot cache"})
        elif path.parts[0] == "v3" and kind == b"blob":
            files[path] = (oid.decode("ascii"), int(size))
            if path.name == "LICENSES.md" and mode.startswith(b"100"):
                license_files.add(path.parent)
    if not files:
        violations.append({"rule": "scope", "path": "v3", "detail": "No v3 files at HEAD"})

    module_bytes = defaultdict(int)
    asset_dirs = set()
    texture_count = 0
    for path, (oid, size) in files.items():
        suffix = path.suffix.lower()
        if suffix in LICENSED_ASSETS:
            asset_dirs.add(path.parent)
        binary = suffix in BINARY_EXTENSIONS
        if suffix in TEXTURES or not binary:
            # Read only the image header or Git's binary-detection prefix.
            with subprocess.Popen(["git", "-C", repo, "cat-file", "blob", oid], stdout=subprocess.PIPE) as blob:
                if suffix in TEXTURES:
                    texture_count += 1
                    try:
                        width, height = image_dimensions(blob.stdout, suffix)
                        if not (0 < width <= MAX_DIMENSION and 0 < height <= MAX_DIMENSION):
                            raise ValueError(f"{width} × {height} is outside the {MAX_DIMENSION} × {MAX_DIMENSION} limit")
                    except (ValueError, struct.error) as error:
                        violations.append({"rule": "texture_dimensions", "path": str(path), "detail": str(error)})
                else:
                    prefix = blob.stdout.read(min(size, 8000))
                    if len(prefix) != min(size, 8000):
                        raise OSError(f"Cannot read committed blob for {path}")
                    binary = b"\0" in prefix
        if binary:
            module = path.parent if len(path.parts) == 2 else PurePosixPath(*path.parts[:2])
            module_bytes[str(module)] += size

    for directory in sorted(asset_dirs - license_files):
        violations.append({"rule": "licenses", "path": str(directory), "detail": "Missing LICENSES.md at HEAD"})
    for module, size in sorted(module_bytes.items()):
        if size > MAX_MODULE_BYTES:
            violations.append({"rule": "binary_budget", "path": module, "detail": f"{size:,} bytes exceeds {MAX_MODULE_BYTES:,}"})
    return {
        "passed": not violations,
        "scope": "HEAD:v3 (tracked .godot paths checked repo-wide)",
        "texture_count": texture_count,
        "texture_max_dimension": MAX_DIMENSION,
        "module_budget_bytes": MAX_MODULE_BYTES,
        "module_binary_bytes": dict(sorted(module_bytes.items())),
        "violations": violations,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, default=Path.cwd())
    parser.add_argument("--output-dir", type=Path, default=Path.cwd())
    options = parser.parse_args()
    report = audit(options.repo)
    status = "PASS" if report["passed"] else "FAIL"
    markdown = [
        f"# v3 release asset audit — {status}", "", report["scope"], "",
        f"- PNG/JPEG textures checked {report['texture_count']} (maximum {MAX_DIMENSION} px on either axis)",
        f"- Binary budget per module {MAX_MODULE_BYTES:,} bytes", "",
    ]
    markdown.extend(f"- `{module}` has {size:,} binary bytes" for module, size in report["module_binary_bytes"].items())
    markdown.extend(["", "## Violations", ""])
    markdown.extend(f"- `{item['path']}` ({item['rule']}) — {item['detail']}" for item in report["violations"])
    if report["passed"]:
        markdown.append("None.")
    options.output_dir.mkdir(parents=True, exist_ok=True)
    (options.output_dir / "audit_report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    (options.output_dir / "audit_report.md").write_text("\n".join(markdown) + "\n", encoding="utf-8")
    print(f"v3 release asset audit: {status} ({len(report['violations'])} violations).")
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
