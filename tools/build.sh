#!/usr/bin/env bash
# Полная сборка: карта -> проверки -> файл места. Нужны rojo и lune в PATH.
set -euo pipefail
cd "$(dirname "$0")/.."
lune run tools/bake_map
lune run tests/server_test
lune run tests/client_test
rojo build -o StealASpecimen.rbxl
