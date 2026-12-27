#!/usr/bin/env bash
# Публикация без Studio через Roblox Open Cloud.
#   ROBLOX_API_KEY=... UNIVERSE_ID=... PLACE_ID=... tools/publish.sh
# Ключ: create.roblox.com -> Open Cloud -> API Keys, доступ "universe-places: write" к вашей игре.
# ВНИМАНИЕ: заменяет текущую опубликованную версию места.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${ROBLOX_API_KEY:?}" "${UNIVERSE_ID:?}" "${PLACE_ID:?}"
curl --fail-with-body -sS -X POST \
  "https://apis.roblox.com/universes/v1/${UNIVERSE_ID}/places/${PLACE_ID}/versions?versionType=Published" \
  -H "x-api-key: ${ROBLOX_API_KEY}" -H "Content-Type: application/octet-stream" \
  --data-binary @StealASpecimen.rbxl
echo
