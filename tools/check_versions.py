#!/usr/bin/env python3
"""Ensure every version declared by an export preset matches the project."""

import re
from pathlib import Path


ROOT = Path(__file__).resolve().parent.parent


def main() -> None:
    project = (ROOT / "project.godot").read_text(encoding="utf-8")
    version_match = re.search(r'^config/version="([^"]+)"$', project, re.MULTILINE)
    if version_match is None:
        raise SystemExit("Missing config/version in project.godot")
    version = version_match.group(1)

    presets = (ROOT / "export_presets.cfg").read_text(encoding="utf-8")
    fields = re.findall(r'^(application/[^\n]*version)="([^"]*)"$', presets, re.MULTILINE)
    if not fields:
        raise SystemExit("No application version fields in export_presets.cfg")

    mismatches = [(key, value) for key, value in fields if value != version]
    if mismatches:
        for key, value in mismatches:
            print(f"{key}={value!r} does not match project version {version!r}")
        raise SystemExit(1)

    print(f"Export preset versions match project version {version} ({len(fields)} fields)")


if __name__ == "__main__":
    main()
