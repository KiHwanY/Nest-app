#!/usr/bin/env bash
# 로컬 DB 를 비우고 마이그레이션을 처음부터 다시 적용한다. 원격에는 영향이 없다.
# PowerSync 가 받아 둔 사본도 함께 버려야 하므로 먼저 끈다.
set -euo pipefail
cd "$(dirname "$0")/.."

PS_SOURCE_URI=unused docker compose --progress quiet -f powersync/docker-compose.yaml down
supabase db reset >/dev/null
tool/start_backend.sh
