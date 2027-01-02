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
workflow = (root / ".github/workflows/ci.yml").read_text(encoding="utf-8")

lines = workflow.splitlines()

def job_block(name):
    start = lines.index(f"  {name}:")
    end = next(
        (i for i in range(start + 1, len(lines)) if re.fullmatch(r"  [A-Za-z0-9_-]+:", lines[i])),
        len(lines),
    )
    return "\n".join(lines[start:end])

linux = job_block("linux")
if "github.repository ==" in linux:
    raise SystemExit("【红】fork ci policy restricts the linux job by repository")

macos = job_block("macos")
guard = "if: ${{ github.repository == 'jhaizhou-ops/S2Arm' &&"
if guard not in macos:
    raise SystemExit("【红】fork ci policy must keep the macos job on the upstream repository only")
if "runs-on: macos-26" not in macos:
    raise SystemExit("【红】fork ci policy no longer finds the expected macos job to gate")

print("Fork CI policy: linux job runs everywhere, macos job is upstream-only (no Mac/iPhone builds in the fork)")
PY
