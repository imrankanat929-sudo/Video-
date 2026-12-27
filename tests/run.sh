#!/usr/bin/env bash
# Все проверки параллельно: каждый серверный тест независим и идёт своим процессом.
set -euo pipefail
cd "$(dirname "$0")/.."
count=$(grep -c '^test(' tests/server_test.luau)
log=$(mktemp -d)
trap 'rm -rf "$log"' EXIT
export log
status=0
{ echo "client_test"; for i in $(seq "$count"); do echo "server_test $i"; done; } |
	xargs -P "$(nproc)" -I{} bash -c 't=$SECONDS; timeout 60 lune run tests/{} >"$log/{}" 2>&1; code=$?; echo "время: $((SECONDS - t)) с" >>"$log/{}"; exit $code' || status=1
cat "$log"/*
awk '/ passed, / { p += $1; f += $3; n++ } END { print "ИТОГО: " p " passed, " f " failed, процессов " n }' "$log"/*
[ "$(grep -l ' passed, ' "$log"/* | wc -l)" -eq $((count + 1)) ] || status=1
exit $status
