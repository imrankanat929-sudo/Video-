#!/usr/bin/env bash
# Полная сборка: карта -> проверки -> файл места. Нужны rojo и lune в PATH.
set -euo pipefail
cd "$(dirname "$0")/.."
lune run tools/bake_map
tests/run.sh
rojo build -o StealASpecimen.rbxl
