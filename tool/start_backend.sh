#!/usr/bin/env bash
# 로컬 Supabase 를 켜고 앱이 쓸 설정 파일(dart_defines.local.json)을 만든다.
# secret key 는 쓰지 않으며 화면에도 출력하지 않는다.
set -euo pipefail
cd "$(dirname "$0")/.."

supabase start -x realtime,storage-api,imgproxy,studio,edge-runtime,logflare,vector,supavisor,postgres-meta >/dev/null

value() { supabase status -o env 2>/dev/null | sed -n "s/^$1=\"\{0,1\}\([^\"]*\)\"\{0,1\}$/\1/p"; }
url=$(value API_URL)
key=$(value PUBLISHABLE_KEY)
if [ -z "$url" ] || [ -z "$key" ]; then
  echo "로컬 Supabase 의 주소나 publishable key 를 읽지 못했다" >&2
  exit 1
fi
printf '{\n  "SUPABASE_URL": "%s",\n  "SUPABASE_PUBLISHABLE_KEY": "%s"\n}\n' "$url" "$key" > dart_defines.local.json
echo "dart_defines.local.json 을 만들었다: $url"
