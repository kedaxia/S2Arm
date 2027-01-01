#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Copyright 2027 S2Arm contributors
set -euo pipefail

ROOT=${1:-$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)}
PYTHON=${PYTHON:-python3}
"$PYTHON" - "$ROOT" <<'PY'
from pathlib import Path
import re
import sys

root = Path(sys.argv[1])
workflow = (root / ".github/workflows/build-windows-launcher.yml").read_text(encoding="utf-8")

def require(condition, description):
    if not condition:
        raise SystemExit(f"【红】Windows release policy missing {description}")

lines = workflow.splitlines()
def job_block(name):
    start = lines.index(f"  {name}:")
    end = next(
        (i for i in range(start + 1, len(lines)) if re.fullmatch(r"  [A-Za-z0-9_-]+:", lines[i])),
        len(lines),
    )
    return "\n".join(lines[start:end])

main_guard = "if: ${{ github.ref == 'refs/heads/main' }}"
for name in ("prepare-assets", "build-windows"):
    require(main_guard in job_block(name), f"main-only {name} job")

zstd_hash = "acb4e8111511749dc7a3ebedca9b04190e37a17afeb73f55d4425dbf0b90fad9"
require(zstd_hash in workflow, "pinned zstd v1.5.7 SHA-256")
require("Get-FileHash $zstdZip -Algorithm SHA256" in workflow, "zstd archive hash calculation")
require("if ($zstdHash -ne '" + zstd_hash + "')" in workflow, "zstd hash rejection")
require(workflow.index("if ($zstdHash -ne '") < workflow.index("Expand-Archive -Path $zstdZip"), "zstd verification before extraction")

require('SOURCE_SHA=$(git rev-parse HEAD)' in workflow, "checked-out source commit capture")
require('基于主线提交 \\`${SOURCE_SHA}\\`' in workflow, "release notes source commit")
require('--target "$SOURCE_SHA"' in workflow, "release target matching the built source")
require("96c8bfc" not in workflow, "removal of the stale hard-coded source commit")

print("Windows release policy: main-only build, verified zstd archive, release notes and tag match the built commit")
PY
