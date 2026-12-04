#!/usr/bin/env bash
# Gnome Guard — run the Gno toolchain checks.
#
# Requires: gno/gnokey/gnodev on PATH, and the gnolang/gno source tree
# as GNOROOT (gno test/fmt/lint cannot resolve stdlib imports without it).
#
#   export PATH="$HOME/.gno/bin:$PATH"
#   export GNOROOT="$HOME/.gno/src"
#   bash scripts/run-tests.sh
#
# Exit code is non-zero if any step fails.
set -euo pipefail
cd "$(dirname "$0")/../gnomeguard"

: "${GNOROOT:?GNOROOT is not set — point it at the gnolang/gno source tree}"
command -v gno >/dev/null || { echo "gno not found on PATH"; exit 1; }

echo "== gno version =="
gno version
echo "== gno fmt =="
gno fmt ./...
echo "== gno lint =="
gno lint ./...
echo "== gno test =="
gno test -v ./...
echo "ALL CHECKS PASSED"
