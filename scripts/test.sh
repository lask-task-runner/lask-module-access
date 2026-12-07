#!/bin/sh
# The static tests of this module, which need no Docker: the module and
# the consistency of its values pass `lask check`, and each case of
# test/exceeds.lask is refused once. test/live.lask, which reaches each
# service, needs Docker and the network: see README.md.
set -eu
cd "$(dirname "$0")/.."
LASK="${LASK:-lask}"

"$LASK" check
"$LASK" check --module test/consistency.lask
"$LASK" fmt --check

cases=$(grep -c '^internal [a-z_]*(.*within' test/exceeds.lask)
out=$("$LASK" check --module test/exceeds.lask 2>&1 || true)
refused=$(printf '%s\n' "$out" | grep -c 'E-TYPE-WITHIN-EXCEEDED' || true)
if [ "$refused" -ne "$cases" ]; then
  printf '%s\n' "$out"
  echo "test/exceeds.lask: $refused of $cases cases refused" >&2
  exit 1
fi
echo "test/exceeds.lask: each of $cases cases refused"
