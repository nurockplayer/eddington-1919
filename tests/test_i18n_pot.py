#!/usr/bin/env python3
"""Keep the generated gettext template valid for translators."""

import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
subprocess.run(["msgfmt", "--check", "-o", "/dev/null", str(ROOT / "locale/messages.pot")], check=True)
