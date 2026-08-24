#!/bin/bash
# Gate: every quick-start template must compile against the current shim and
# render something. This is what stops a kernel change from quietly breaking
# the examples people learn from.
set -uo pipefail
cd "$(dirname "$0")/.."
fail=0
shopt -s nullglob
for f in Templates/*.swift; do
    if ! ./Tools/verify-template.sh "$f"; then fail=1; fi
done
if [ "$fail" -ne 0 ]; then echo; echo "TEMPLATE GATE FAILED"; exit 1; fi
echo; echo "All templates pass."
