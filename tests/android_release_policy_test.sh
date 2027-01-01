#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Copyright 2027 S2Arm contributors
set -euo pipefail

ROOT=${1:-$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)}
PYTHON=${PYTHON:-python3}
"$PYTHON" - "$ROOT" <<'PY'
from pathlib import Path
import sys

root = Path(sys.argv[1])
build = (root / ".github/workflows/build-android-apk.yml").read_text(encoding="utf-8")
publish = (root / ".github/workflows/publish-apk-release.yml").read_text(encoding="utf-8")

def require(text, marker, where):
    if marker not in text:
        raise SystemExit(f"【红】Android release policy missing {where}: {marker}")

require(build, "if: ${{ github.ref == 'refs/heads/main' }}", "main-only build")
require(build, "S2ARM_SIGNING_KEY_B64 is required for an updatable release APK.", "persistent signing key gate")
if "python3 android/tools/apk_sign.py key \"$KEY_FILE\"" in build:
    raise SystemExit("【红】Android release policy permits an ephemeral signing key")

for marker, where in (
    ("github.ref == 'refs/heads/main'", "main-only publisher"),
    ("github.event.workflow_run.head_branch == 'main'", "main source branch"),
    ("github.event.workflow_run.head_repository.full_name == github.repository", "same-repository source"),
    (".head_branch == \"main\"", "validated source branch"),
    (".conclusion == \"success\"", "successful source run"),
    (".event == \"workflow_dispatch\"", "expected source event"),
    (".workflow_id == $workflow_id", "expected source workflow"),
    ("--target \"$SOURCE_SHA\"", "release tag commit provenance"),
):
    require(publish, marker, where)

if publish.index("EXPECTED_WORKFLOW_ID=") > publish.index("gh run download"):
    raise SystemExit("【红】Android release policy downloads the artifact before validating its source")

print("Android release policy: main-only build, persistent signing, verified source run and commit target")
PY
