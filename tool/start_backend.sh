#!/usr/bin/env bash
# 로컬 Supabase 와 PowerSync 를 켜고 앱이 쓸 설정 파일(dart_defines.local.json)을 만든다.
# secret key 는 쓰지 않으며 화면에도 출력하지 않는다.
set -euo pipefail
cd "$(dirname "$0")/.."

mail=http://127.0.0.1:54324
sync=http://127.0.0.1:54380
compose=(docker compose --progress quiet -f powersync/docker-compose.yaml)

supabase start -x realtime,storage-api,imgproxy,studio,edge-runtime,logflare,vector,supavisor,postgres-meta >/dev/null

value() { supabase status -o env 2>/dev/null | sed -n "s/^$1=\"\{0,1\}\([^\"]*\)\"\{0,1\}$/\1/p"; }
url=$(value API_URL)
key=$(value PUBLISHABLE_KEY)
if [ -z "$url" ] || [ -z "$key" ]; then
  echo "로컬 Supabase 의 주소나 publishable key 를 읽지 못했다" >&2
  exit 1
fi

# 브랜치를 바꾸면 메일 템플릿 파일의 연결이 끊겨 코드 없는 기본 메일이 나간다.
# 인증 서버는 첫 메일을 보낸 뒤에야 템플릿을 다시 읽으므로 몇 번 보내 본다.
# 기본 메일의 링크에도 숫자 6개가 이어질 수 있어 낱말로 떨어진 것만 코드로 본다.
# 인자는 보내 볼 횟수다.
mail_has_code() {
  local address id
  for _ in $(seq 1 "$1"); do
    address="check-$(openssl rand -hex 12)@example.test"
    curl -s -o /dev/null --max-time 10 -X POST "$url/auth/v1/otp" \
      -H "apikey: $key" -H 'Content-Type: application/json' -d "{\"email\":\"$address\"}" || true
    sleep 1
    id=$(curl -s "$mail/api/v1/search?query=to:$address" | grep -o '"ID":"[^"]*"' | head -1 | cut -d'"' -f4 || true)
    if [ -n "$id" ] && curl -s "$mail/view/$id.txt" | grep -Eqw '[0-9]{6}'; then
      return 0
    fi
  done
  return 1
}
if ! mail_has_code 6; then
  docker restart supabase_kong_nest supabase_auth_nest >/dev/null
  # 인증 서버는 템플릿을 읽지 못하면 10초 뒤에 다시 읽는다.
  if ! mail_has_code 25; then
    echo "로그인 메일에 6자리 코드가 없다. supabase/templates/code.html 을 확인한다" >&2
    exit 1
  fi
fi

# 비밀번호는 켤 때마다 새로 만들고 파일에 남기지 않는다.
password=$(openssl rand -hex 24)
docker exec -i supabase_db_nest psql -q -v ON_ERROR_STOP=1 -U postgres \
  <<<"alter role powersync_role login password '$password';"
# PowerSync 의 저장소는 끌 때 사라지므로 새로 켜면 새 복제 슬롯을 만든다. 남은 옛
# 슬롯은 개수 한도(5)를 채우고 WAL 을 쌓으므로 지운다.
if [ -z "$(PS_SOURCE_URI=unused "${compose[@]}" ps -q --status running storage)" ]; then
  docker exec -i supabase_db_nest psql -q -v ON_ERROR_STOP=1 -U postgres -o /dev/null \
    <<<"select pg_drop_replication_slot(slot_name) from pg_replication_slots where not active and slot_name like 'powersync\_%';"
fi
export PS_SOURCE_URI="postgresql://powersync_role:$password@supabase_db_nest:5432/postgres"
"${compose[@]}" up -d

for attempt in $(seq 1 60); do
  if curl -sf -o /dev/null "$sync/probes/readiness"; then break; fi
  if [ "$attempt" = 60 ] || [ -z "$("${compose[@]}" ps -q --status running service)" ]; then
    echo "PowerSync 가 시작되지 않았다" >&2
    "${compose[@]}" logs --no-log-prefix --tail 5 service >&2
    exit 1
  fi
  sleep 1
done

printf '{\n  "SUPABASE_URL": "%s",\n  "SUPABASE_PUBLISHABLE_KEY": "%s",\n  "POWERSYNC_URL": "%s"\n}\n' \
  "$url" "$key" "$sync" > dart_defines.local.json
echo "dart_defines.local.json 을 만들었다: $url, $sync"
