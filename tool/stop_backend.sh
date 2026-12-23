#!/usr/bin/env bash
# 로컬 PowerSync 와 Supabase 를 끈다. DB 내용은 남는다.
set -euo pipefail
cd "$(dirname "$0")/.."

PS_SOURCE_URI=unused docker compose --progress quiet -f powersync/docker-compose.yaml down
supabase stop
