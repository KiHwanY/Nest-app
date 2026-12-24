# Stage 3 — 동기화

> 상태: **승인됨**(2026-12-23, Q1~Q6 모두 추천안). 3a 완료(2026-12-23), 3b 완료(2026-12-24), 3c 구현·QA 완료(2026-12-24, 병합 전 T17 의 AC27 이 남음. 사용자 준비물 필요). 구현하며 달라진 점은 "구현하며 바꾼 것" (3b), (3c) 에 적는다. 외부 사실의 확인일은 모두 2026-12-23 이다. "확인 필요" 는 문서나 소스로 확인하지 못한 것이고 T1 에서 실행해 본다.
> 관련: [architecture.md](../architecture.md), [ADR 001](../decisions/001-sync-engine.md), [stage-1.md](stage-1.md), [stage-2.md](stage-2.md), [Stage 2 QA](../qa/stage-2-report.md)

## 목표

그룹의 장보기 목록을 구성원끼리 자동으로 공유하고, 오프라인에서 쓴 내용을 재연결 때 올리며, 충돌을 정해진 규칙대로 푼다.

## 범위

- 서버 `shopping_items`, 변경 RPC, publication, Sync Streams, 로컬 PowerSync 서비스
- `lib/sync` 의 연결·업로드·거부 처리
- 목록 전환(이 휴대폰 / 그룹), 이 휴대폰 목록을 그룹으로 복사, 담당자
- 그룹·구성원 조회를 캐시에서 동기화 테이블로 전환
- 동기화 상태 표시, 로그아웃·계정 전환 때의 정리
- 두 기기 충돌 자동 시험, 메일 템플릿 끊김(QA E1) 방지

## 범위 밖

- 그룹당 여러 목록, 수동 정렬, 항목별 변경 이력, 충돌을 사용자가 고르는 화면
- 가계부(4단계), 푸시와 백그라운드 동기화(5단계). 앱이 꺼져 있으면 다음에 켤 때 동기화한다
- 운영 서버, 오래된 삭제 행의 물리 정리, 로컬 DB 암호화

### 단계 나누기

| PR | 내용 | 작업 | 끝났을 때 |
| --- | --- | --- | --- |
| 3a | 서버, 로컬 서비스, 동기화 계층, 두 기기 시험 | T1~T8 | 화면 변화 없음. 앱은 아직 연결하지 않고 시험에서만 동기화된다 |
| 3b | 그룹 조회 전환, 목록 전환, 상태 표시, 로그아웃 정리 | T9~T13 | 앱에서 그룹 목록이 공유된다 |
| 3c | 담당자, 가져오기, E2E, 개발 서버 확인 | T14~T17 | 단계 완료 |

연결을 켜는 3b 에 로그아웃·계정 전환 정리를 함께 넣는다. 나누면 그 사이에 다른 계정으로 변경이 올라갈 수 있다.

## 설계

### 결정 1: 이 휴대폰 목록과 그룹 목록은 따로 있고, 화면에서 고른다

| 비교 | **A. 목록을 골라 본다 (채택)** | B. 그룹에 들어가면 자동으로 합친다 | C. 두 목록을 한 화면에 섞는다 |
| --- | --- | --- | --- |
| 개인 항목이 모르게 공유될 위험 | 없음 | **있음** | 추가할 때마다 헷갈림 |
| 로그아웃·탈퇴 뒤 | 이 휴대폰 목록이 그대로 있음 | 되돌리기 어려움 | 일부만 사라짐 |

| 상황 | 보이는 목록 |
| --- | --- |
| 로그인 안 함, 그룹 없음 | 이 휴대폰(`local_shopping_items`). 화면은 지금과 같다 |
| 그룹이 있음 | 제목 `우리집 ▾` 을 눌러 그룹들과 "이 휴대폰" 중에서 고른다 |
| 고른 적 없음 | 가장 먼저 만들어진 그룹(id 가 가장 작은 것) |
| 만들기·참여 성공 | 그 그룹을 고른 것으로 저장한다 |
| 보던 그룹이 사라짐 | **이 휴대폰**으로 바꾸고 안내한다. 다른 그룹으로 자동 전환하지 않는다(엉뚱한 가족에게 항목이 갈 수 있다). 입력 중인 글자는 남긴다 |

- "현재 그룹" 은 장보기 화면의 선택일 뿐 권한과 무관하다. `cache_current_list` 에 저장하고 로그아웃하면 지운다. 모든 그룹의 데이터를 항상 받아 두므로 오프라인에서도 전환된다.
- 쓰기는 화면이 보여 주던 목록 id 를 명시하고, 같은 트랜잭션에서 그 그룹이 아직 있는지 확인한다. 없으면 저장하지 않고 알린다.

### 결정 2: 가져오기는 복사이고, 원본은 남긴다

사용자가 그룹 목록에서 "이 휴대폰의 물건 N개를 '우리집'에 추가할까요?" 를 확인했을 때만 실행한다. 자동으로 하지 않는다.

1. 삭제되지 않은 항목을 대상으로 한 트랜잭션을 연다.
2. `local_shopping_copies`(원본 id + 그룹 id → 새 id)를 찾는다. 없으면 원래 순서대로 새 UUID v7 을 만들어 기록한다.
3. 새 id 로 `shopping_items` 에 넣는다. 이미 있으면(삭제 표시된 행 포함) 건너뛴다.
4. 원본은 고치지 않는다. 화면에서도 숨기지 않는다.

| 경우 | 결과 |
| --- | --- |
| 중간에 앱이 꺼짐 | 트랜잭션이 되돌려져 0건. 다시 하면 된다 |
| 두 번 실행, 두 번 탭 | 같은 새 id 를 쓰므로 0건 추가 |
| 보내기 전에 로그아웃해 큐를 버림 | 다시 가져오면 **같은 id** 로 넣고 서버는 이미 있는 id 를 무시한다 |
| 그룹에서 이미 지운 항목 | 되살아나지 않는다 |
| 같은 항목을 두 그룹에 | 그룹마다 id 가 달라 충돌하지 않는다 |

원본과 같은 id 를 쓰지 않는 이유가 마지막 줄이다. N 은 "대응하는 새 id 가 그룹 목록에 없는 항목" 의 수이며, 첫 동기화가 끝난 뒤에만 보인다. stage-1 결정 1의 "복사 후 로컬 비우기" 는 하지 않는다.

### 결정 3: 읽기 권한은 Sync Streams 가 강제한다

- 새 프로젝트에는 Sync Rules 가 아니라 **Sync Streams**(`edition: 3`)를 쓴다. 기능 상태는 GA 이고 서비스 1.20.0 이상이 필요하다. [기능 상태](https://docs.powersync.com/resources/feature-status), SDK 2.6.5 에 든 안내(`skills/powersync-sdk/references/sync-config.md`)
- PowerSync 는 `BYPASSRLS` 역할로 테이블을 읽는다. [연동 문서](https://docs.powersync.com/integration-guides/supabase-+-powersync) **따라서 RLS 는 다운로드를 막지 못하고, 아래 스트림의 조건이 유일한 방어선이다.** AC5 로 매번 검사한다.
- 모두 `auto_subscribe` 로 받는다. 클라이언트가 보내는 매개변수로 범위를 정하지 않는다(서명되지 않은 값이다).

```yaml
# powersync/sync-config.yaml
config:
  edition: 3
streams:
  my_groups:
    auto_subscribe: true
    with:
      my_group_ids: SELECT group_id FROM group_members WHERE user_id = auth.user_id() AND deleted_at IS NULL
    queries:
      - SELECT id, name FROM groups WHERE id IN my_group_ids AND deleted_at IS NULL
      - SELECT id, group_id, user_id, role FROM group_members WHERE group_id IN my_group_ids AND deleted_at IS NULL
      - SELECT id, group_id, name, quantity, checked_at, assignee_id, updated_at, deleted_at FROM shopping_items WHERE group_id IN my_group_ids
  my_peers:
    auto_subscribe: true
    query: |
      SELECT profiles.id, profiles.display_name FROM profiles
      INNER JOIN group_members AS peer ON peer.user_id = profiles.id
      INNER JOIN group_members AS me ON me.group_id = peer.group_id
      WHERE me.user_id = auth.user_id() AND me.deleted_at IS NULL AND peer.deleted_at IS NULL
```

- `IN (SELECT ...)`, CTE 의 추가 조건, 여러 번의 `INNER JOIN` 은 지원된다. [Queries](https://docs.powersync.com/sync/streams/queries), [CTE](https://docs.powersync.com/sync/streams/ctes), [Supported SQL](https://docs.powersync.com/sync/supported-sql) 하위 질의 안의 `IS NULL` 도 동작한다(T1). 결과로 내보내는 테이블에 별칭을 붙이면 기기의 테이블 이름까지 바뀌므로 `profiles` 에는 붙이지 않는다(T1).
- **나가거나 내보내지면** 그 그룹의 묶음(bucket)이 대상에서 빠져 기기에서 지워진다. 오프라인이면 다음 연결 때 지워진다. 그 전에 이미 본 내용은 회수할 수 없다.
- **삭제 표시된 항목도 내려보낸다.** 빼면 삭제가 올라간 직후 로컬에서 행이 사라져 "실행 취소" 가 아무것도 바꾸지 못한다. 화면은 지금처럼 `deleted_at IS NULL` 로 거른다.
- 한도는 사용자당 묶음 1,000개와 조회 결과 1,000행이다. [Bucket count](https://docs.powersync.com/sync/streams/bucket-count) 그룹 10개·정원 20명이면 최악이 약 220 이라 여유가 있다.

### 결정 4: 업로드도 RPC 로 한다

2단계 결정 4(앱에 테이블 쓰기 권한을 주지 않는다)를 그대로 따른다.

| 비교 | **RPC `apply_shopping_changes` (채택)** | 테이블 직접 쓰기 + RLS |
| --- | --- | --- |
| 필드 규칙, 서버 시각 | 함수 안에서 처리 | 트리거로 흩어짐 |
| 거부 이유 | 항목마다 상태로 응답 | `42501` 하나. UPDATE 는 대상 0행이면 오류도 없음 |
| 요청 수 | 최대 100건씩 1회 | 항목마다 1회 |

```
apply_shopping_changes(user_id uuid, changes jsonb) returns jsonb
요청: [{"op":"put|patch","id":"…","data":{바뀐 컬럼만},"previous":{"checked_at":…}}]
응답: [{"id":"…","status":"applied|ignored|rejected","reason":"not_allowed|invalid|limit_reached"}]
```

- **부분 갱신**: SDK 의 PATCH 에는 바뀐 컬럼만 들어 있다([crud.dart](https://pub.dev/packages/powersync), 2.6.5 소스). 서버는 `data` 에 있는 키만 고친다. `updated_at` 은 무시하고 서버 시각을 쓴다. `group_id` 는 바꿀 수 없다.
- **멱등성**: PUT 은 `on conflict (id) do nothing`. 이미 있는 id 가 다른 그룹 것이면 `not_allowed`. PATCH 재전송은 같은 값을 다시 쓴다. 응답을 잃고 재시도하는 몇 초 사이에 다른 사람이 같은 필드를 고쳤다면 덮을 수 있다. 이 틈은 수용한다.
- **계정 섞임 방지**: `user_id` 가 `auth.uid()` 와 다르면 요청 전체를 `wrong_user` 로 거부한다.
- 구성원 확인은 그룹 행을 id 순으로 `for no key update` 로 잠그고 한다. 내보내기(`for update`)와 순서가 정해져, 내보낸 뒤의 쓰기는 반드시 거부된다. 같은 그룹의 쓰기도 하나씩 처리돼 항목 한도를 동시 요청으로 넘을 수 없다(처음 설계는 `for share`).
- 항목마다 예외 블록을 두고 값 오류(SQLSTATE 22·23)만 `invalid` 로 바꾼다. 교착이나 시간 초과는 요청 전체를 실패시켜 재시도하게 한다.

**큐가 막히지 않게 하는 규칙.** 큐는 순서대로 처리되고, 앞의 변경이 남아 있으면 새로 받은 데이터도 적용되지 않는다. 재시도로 풀리지 않는 쓰기는 2xx 로 이유를 돌려주고 완료 처리하라는 것이 공식 권장이다. [Write validation](https://docs.powersync.com/handling-writes/handling-write-validation-errors), [Consistency](https://docs.powersync.com/architecture/consistency)

| 결과 | 처리 |
| --- | --- |
| 2xx, `applied`·`ignored` | 완료 |
| 2xx, `rejected` | `sync_rejections` 에 기록한 뒤 완료. 다음 동기화에서 로컬이 서버 상태로 돌아간다 |
| 오프라인, 시간 초과, 5xx, 408, 429 | 큐에 두고 5초 간격 재시도(SDK 기본값). 동기화 연결도 끊겨 있으면 다시 연결된 직후나 다음 쓰기 때 보낸다 |
| 401 | 토큰을 새로 받아 재시도. 새 토큰도 거부되면 1분 안에는 다시 갱신하지 않는다 |
| `not_authenticated`(계정 삭제됨) | 로그아웃 처리(결정 7) |
| 요청 전체가 SQLSTATE 22·23 | 1건씩 나눠 보내고, 혼자서도 실패하는 것만 `invalid` 로 기록 |
| 그 밖의 4xx(함수 없음, 권한 설정 등) | **버리지 않는다.** 서버 배포 문제이므로 큐에 두고 오류로 표시한다 |

- 이름에 U+0000 이나 짝 없는 서로게이트가 있으면 Postgres 가 JSON 자체를 거부해 큐가 막힌다. 보내기 전에 업로더가 제거한다.
- **거부 알림**: 동기화 상태 줄에 "보내지 못한 변경 2개" 를 보이고, 누르면 이름과 이유를 보인다. 추가가 거부된 항목은 "이 휴대폰 목록에 담기" 로 살릴 수 있다. 내보내진 사람이 오프라인에서 적은 내용이 말없이 사라지지 않게 하기 위해서다.

### 결정 5: 충돌 정책

**기기 시계는 어떤 판정에도 쓰지 않는다.** 순서는 서버가 받은 순서다. PowerSync 의 기본 방식도 서버가 받은 순서의 필드 단위 LWW 이고, 여기에 아래 예외를 RPC 로 더한다. [Update conflicts](https://docs.powersync.com/handling-writes/handling-update-conflicts)

| 필드·상황 | 규칙 | 예 |
| --- | --- | --- |
| 서로 다른 필드 | 둘 다 반영 | A 는 체크, B 는 수량 → 둘 다 남는다 |
| 이름 | 나중에 서버에 닿은 값 | 오래 오프라인이던 기기의 값이 이길 수 있다. 수용 |
| 수량 | 이름과 같다. 숫자를 합치지 않는다 | "2개" 와 "3개" → 나중 것 |
| 체크 | 나중에 닿은 상태. 켤 때 이미 켜져 있으면 처음 시각을 유지하고, 시각은 서버가 정한다 | 둘 다 체크 → 체크, 순서도 그대로 |
| 담당자 | 나중에 닿은 값. 그 사람이 지금 구성원이 아니면 비운다 | 나간 사람 지정 → 담당자 없음 |
| 삭제 대 수정 | **삭제가 이긴다.** 삭제된 항목의 수정·체크는 `ignored` | B 가 지운 우유를 A 가 고침 → 삭제 유지 |
| 완료 항목 삭제 대 체크 해제 | 지운 사람은 **완료로 알고** 지웠는데 서버에서는 해제돼 있으면 삭제를 `ignored` | A 가 오프라인에서 "비우기", B 는 "다시 필요" 로 해제 → 남는다 |
| 되살리기 | "실행 취소"(`deleted_at` 을 비우는 PATCH)만 되살린다. 늦게 온 추가·수정·재전송은 되살리지 못한다 | |
| 동시에 같은 이름 추가 | 둘 다 남긴다 | "우유" 2개 |
| 정렬 | 저장하지 않아 충돌이 없다. 미완료는 `id` 내림차순, 완료는 `checked_at` 내림차순 | 시계가 틀린 기기의 항목은 위치만 어긋나고, 모든 기기에서 같은 순서다 |
| `group_id` | 바꿀 수 없음 | |

- **`updated_at` 의 의미**: 동기화 테이블에서는 "서버가 마지막으로 바꾼 시각" 이다. 올라가기 전의 로컬 값은 임시 표시값이고 비교에 쓰지 않는다. `local_*` 테이블은 지금처럼 기기 시각이다.
- 완료 삭제 예외에는 변경 전 `checked_at` 이 필요하다. SDK 의 `trackPreviousValues` 로 이 컬럼만 함께 보낸다.
- 담당자가 나가거나 내보내지면 서버 트리거가 그 그룹 항목의 담당자를 비운다. 다시 참여해도 복구하지 않는다.

### 결정 6: 그룹 캐시를 동기화 테이블로 바꾼다

| 2단계 테이블 | 3단계 | 시점 |
| --- | --- | --- |
| `cache_groups`, `cache_group_members` | 삭제하고 `groups`, `group_members`, `profiles`(동기화, 앱은 읽기만)로 대체 | T9(3b). 서버 사본이라 정의를 없애도 잃는 것이 없다 |
| `cache_profiles` | **유지.** 내 이름만 담는다 | 로그인 직후 이름 확인이 PowerSync 상태에 좌우되면, 서비스가 멈췄을 때 기존 사용자에게 이름 입력 화면이 뜬다 |

- 그룹 변경 명령은 계속 온라인 RPC 다. 성공한 뒤 **동기화 테이블이 기대한 상태가 될 때까지 최대 10초 기다린다**(만들기·참여는 그룹이 나타남, 이름은 새 이름, 나가기·삭제는 사라짐, 내보내기는 구성원이 빠짐, 넘기기는 역할이 바뀜). RPC 응답을 화면에 직접 넣지 않는다.
- 10초를 넘기면 실패가 아니라 "변경됐어요. 곧 목록에 나타나요" 로 안내한다. 2단계의 `refreshed: false` 화면을 그대로 쓴다.
- 나가기·삭제 재시도의 `not_allowed` 는 그룹이 로컬에서 사라졌는지로 판정한다.
- 갱신 번호, 늦은 응답 처리, `refresh()`, 당겨서 새로고침은 없앤다. "그룹 없음" 은 첫 동기화가 끝난 뒤에만 보인다.
- 특정 시점까지 동기화됐는지 확인하는 SDK 기능(checkpoint requests)은 alpha 라서 쓰지 않는다. [기능 상태](https://docs.powersync.com/resources/feature-status)

### 결정 7: 인증, 로그아웃, 계정 전환

**토큰**: Supabase access token 을 그대로 쓴다. PowerSync 는 JWKS 로 서명을 확인하고 대상(`aud`)은 `authenticated` 다. [Supabase Auth](https://docs.powersync.com/configuration/auth/supabase-auth)

| 환경 | 서명 | 설정 |
| --- | --- | --- |
| 로컬 | CLI 가 ES256 으로 서명한다고 SDK 안내에 적혀 있다. CLI 3.7.0 은 **확인 필요**(T1) | `jwks_uri` 를 직접 지정, `audience: [authenticated]`, `block_local_jwks: false` |
| 개발(Cloud) | 비대칭 키를 쓴다. 새 프로젝트의 기본값은 공식 문서에서 찾지 못해 **대시보드에서 확인** | "Use Supabase Auth" 켬, 비밀 칸은 비움 |

대칭 키(HS256)는 PowerSync 에 서명 비밀을 넘겨야 하므로 쓰지 않는다. Supabase 도 권장하지 않는다. [Signing keys](https://supabase.com/docs/guides/auth/signing-keys)

- 만료 전이나 401 뒤에는 SDK 가 `invalidateCredentials()` 를 부르고 다시 요청한다(2.6.5 소스). 그때 `refreshSession()` 을 한 번 실행하고, 평소에는 현재 세션의 토큰을 준다. 갱신이 네트워크 문제로 실패하면 로그아웃하지 않고 재시도한다.
- 내보낸 사람의 토큰이 살아 있어도 스트림 조건이 매번 구성원 여부를 보므로 데이터를 받지 못한다.

**기기의 동기화 데이터에는 주인이 있다.** `sync_owner` 에 계정 id 를 저장하고, 연결하기 전에 지금 로그인한 계정과 비교한다. 다르면 먼저 비운다. 앱이 중간에 꺼져도 남의 변경을 내 이름으로 올리지 않는다.

| 사건 | 동기화 데이터와 큐 | `local_*` |
| --- | --- | --- |
| 로그아웃, 보낼 것 없음 | 비운 뒤 세션 제거 | 유지 |
| 로그아웃, 보낼 것 있음 | 최대 5초 전송을 시도하고, 남으면 "보내지 못한 변경 3개가 사라져요" → [취소] [버리고 로그아웃] | 유지 |
| 서버가 세션을 거부 | 보낼 것이 없으면 비운다. 있으면 **숨기고 보관**한다. 같은 계정으로 로그인하면 이어서 보낸다 | 유지 |
| 보관 중에 다른 계정으로 로그인 | 로그인 화면에 "다른 계정으로 로그인하면 이전 계정이 보내지 못한 변경 3개가 지워져요" 를 먼저 보이고, 로그인하면 비운다 | 유지 |
| 계정 삭제 | 확인 창에 포함해 알리고 비운다. 이 계정의 `sync_rejections` 도 지운다 | 유지 |

비우기는 `disconnectAndClear(clearLocal: false, soft: false)` 를 쓴다. `clearLocal: false` 여야 localOnly 테이블이 남는다. `soft: true` 는 내부 사본을 남기므로 계정이 바뀔 수 있는 이 앱에는 쓰지 않는다(2.6.5 소스 주석). 로그아웃 순서는 **비우기 → 세션 제거 → `cache_*` 비우기**다. 비운 뒤 꺼지면 아직 로그인 상태라 다시 받으면 되고, 세션을 지운 뒤 꺼지면 다음에 켤 때 `cache_*` 를 비운다.

### 결정 8: 동기화 상태 표시

그룹 목록일 때만 앱바 아래 한 줄로 보인다. 이 휴대폰 목록에는 보이지 않는다.

| 상태 | 표시 |
| --- | --- |
| 정상, 보낼 것 없음 | 아무것도 보이지 않음 |
| 받는 중(첫 동기화) | "목록을 받는 중이에요". 이때 "살 물건이 없어요" 는 보이지 않는다 |
| 오프라인(5초 이상) | 아이콘 + "오프라인 · 보낼 변경 3개" |
| 전송 중(2초 이상) | "변경 3개 보내는 중" |
| 서버 문제(4xx, 서비스 중지, 설정 오류) | "동기화에 문제가 있어요 · 보낼 변경 3개" + [다시 시도] |
| 거부 있음 | "보내지 못한 변경 2개" + [보기] |

- 숫자는 큐의 기록 수가 아니라 **서로 다른 항목 수**다.
- 줄을 누르면 마지막 동기화 시각, 보낼 변경 수, 거부 목록을 보인다.
- 접근성: 색이 아니라 아이콘과 글자로 구분한다. `liveRegion` 은 상태 **종류가 바뀔 때만** 읽는다(숫자가 바뀔 때마다 읽지 않는다). 버튼은 48dp 이상, 글자 2배에서 줄바꿈한다. 체크박스의 라벨에 담당자를 포함한다("우유, 2개, 담당 엄마").
- 2단계의 `NotSharedNotice` 와 `groups.notShared` 를 지운다. 만들기·참여 뒤에는 "이제 '우리집' 장보기를 함께 써요" 를 보인다.

### 구현하며 바꾼 것(3b)

| 설계 | 구현 | 이유 |
| --- | --- | --- |
| 로그아웃: `cache_*` 를 비운 뒤 세션 제거 | 세션을 먼저 제거 | 로그인한 채 내 이름 사본이 사라지면 이름 입력 화면이 잠깐 보인다 |
| 고른 적 없으면 가장 먼저 만들어진 그룹 | 그 선택을 바로 저장 | 저장하지 않으면 그 그룹이 사라졌을 때 다음 그룹으로 자동 전환된다 |
| 목록과 현재 선택을 따로 구독 | 하나로 합침(`ShoppingLists`) | 둘이 어긋난 순간이 화면에 보이지 않게 한다 |
| 만든 뒤 "이제 '우리집' 장보기를 함께 써요" | 그룹 화면의 [장보기 열기] 아래 "'우리집' 장보기를 함께 써요" 로 항상 표시 | 참여 직후 열리는 화면이고, 놓쳐도 다시 볼 수 있다 |
| 첫 동기화 전에는 "목록을 받는 중이에요" | 오프라인이 5초 이어지면 오프라인 표시가 대신 보임 | 받을 수 없는데 받는 중이라고 하지 않는다 |
| 표에 우선순위 없음 | 문제 > 거부 > 받는 중 > 오프라인 > 전송 중 순으로 하나만 표시 | 여러 줄이 목록을 가리지 않게 한다 |
| 엔진이 비울 때 주인 기록은 마지막에 지움 | 세는 것과 숨김 표시를 한 트랜잭션에서 먼저 하고, 숨긴 뒤의 쓰기는 거부 | 비우는 중의 빈 목록을 "그룹이 사라졌다" 로 착각하지 않고, 센 뒤에 쓴 변경이 묻지 않고 버려지지 않는다 |
| 세션이 끊기면 `cache_*` 를 바로 비움 | 동기화 데이터가 숨겨진 뒤에 비움 | 고른 기록이 먼저 사라지면 다른 그룹으로 넘어간다 |
| 이 휴대폰 목록에는 상태 줄 없음 | 거부된 변경이 있을 때만 그 한 줄을 표시 | 하나뿐인 그룹에서 내보내지면 이 목록만 남아, 보내지 못한 변경을 볼 곳이 없었다(QA D2). 결정 4의 "말없이 사라지지 않게" 를 따른다 |
| 연결 중에는 표시 없음 | 받은 적이 있는데 연결이 5초 넘게 걸리면 "오프라인" | 만료된 세션으로 오프라인에서 켜면 토큰 갱신에 10초 넘게 걸린다 |
| 성공하면 그 그룹을 고른 것으로 저장 | 결과가 10초 안에 도착했을 때만 | 아직 없는 그룹을 고르면 "사라진 그룹" 으로 처리된다. 나중에 화면에서 고르면 된다 |

"버리고 로그아웃" 을 고르기 직전에 이미 보낸 요청은 서버에서 처리될 수 있다. 취소할 방법이 없고 남의 이름으로 기록되지도 않으므로 그대로 둔다.

### 구현하며 바꾼 것(3c)

| 설계 | 구현 | 이유 |
| --- | --- | --- |
| 가져오기 확인 문구만 정함 | 그룹 목록 맨 위의 안내로 묻고 [안 할래요] 로 접을 수 있음. 접어도 목록 고르기에서 가져올 수 있음 | 가져올 생각이 없는 사람에게 계속 묻지 않으면서, 나중에 할 길을 남긴다. 접은 기록은 `cache_dismissed_imports` 라 로그아웃하면 지워진다 |
| 수정은 이름과 수량을 함께 씀 | 시트를 연 때와 달라진 이름·수량·담당자만 한 트랜잭션으로 쓴다 | 한 항목만 고친 저장이, 그사이 다른 사람이 바꾼 다른 값을 덮지 않게 한다(결정 5) |
| 가져온 완료 항목의 순서는 정하지 않음 | 올라가면 완료한 순서가 아니라 최근에 추가한 순서로 바뀐다 | 완료 시각은 받은 때로 서버가 정한다(결정 5). 완료한 물건의 순서라 그대로 둔다(QA) |
| 거부된 추가는 이 휴대폰 목록에 담음 | 가져왔던 항목이고 내용이 같은 원본이 있으면 기록만 지운다. 그룹에서 고친 것이면 새로 담는다 | 같은 물건이 두 개가 되고, 다시 가져올 때 그룹에도 두 번 들어간다 |
| 거부 기록은 사용자가 확인할 때 지움 | 같은 id 의 추가가 나중에 들어가면 저절로 지운다 | 다시 가져와 성공했는데 "보내지 못한 변경" 이 남지 않게 한다 |

### 폴더 구조

```
powersync/            sync-config.yaml, service.yaml, docker-compose.yaml    (+)
supabase/migrations/  20261224000100_shopping_items.sql, 20261224000200_powersync.sql (+)
tool/                 start_backend.sh (~), reset_backend.sh, stop_backend.sh (+)
lib/sync/
  local_table_spec.dart (~), local_store.dart (~)
  sync_engine.dart, sync_backend.dart, sync_tables.dart (sync_owner, sync_rejections)  (+)
  powersync/  powersync_local_store.dart (~), powersync_sync_engine.dart, upload_queue.dart, rejection_log.dart, backend_authenticator.dart (+)
  reread_stream.dart (+)
lib/core/backend/     backend_config.dart (~ POWERSYNC_URL), supabase_sync_backend.dart, sync_connection.dart (+)
lib/core/db/          app_database.dart (~), sync_providers.dart (+ 화면이 동기화 상태를 읽는 곳)
lib/features/shopping/
  domain/        group_shopping_repository.dart, list_directory.dart (+ ShoppingListRef 포함)
  data/          shopping_items_table.dart (~ 두 목록), drift_item_repository.dart (공통 규칙), drift_group_shopping_repository.dart,
                 drift_list_directory.dart, drift_device_list_importer.dart, import_tables.dart (+)
  presentation/  sync_notice, widgets/ list_switcher, sync_status_bar, sync_details_sheet(거부 목록 포함), assignee_picker, import_card (+)
lib/features/groups/data/   synced_group_tables.dart, synced_groups.dart (+) / group_cache*.dart (-)
test_backend/sync/    두 기기 시험, support/device.dart, support/network_switch.dart (+)
```

**의존 규칙은 바꾸지 않는다.**

- 엔진 패키지는 `lib/sync` 만, `supabase_flutter` 는 `core/backend` 와 `features/*/data` 만 import 한다. 둘은 `SyncBackend` 인터페이스로 만난다.
- 업로더는 feature 를 모른다. 어떤 RPC 를 부를지는 테이블 스펙의 `uploadFunction` 이 정한다. 조립은 지금의 예외 파일 `core/db/app_database.dart` 가 하므로 예외를 늘리지 않는다. 4단계 가계부도 스펙만 추가하면 된다.
- 장보기가 그룹 이름과 구성원을 읽을 때는 groups 의 `data` 를 import 하지 않고 `AppDatabase` 의 테이블을 직접 조회한다.

### 핵심 클래스·인터페이스 시그니처

```dart
// sync/local_table_spec.dart
final class LocalTableSpec { // 기존 필드에 추가
  final String? uploadFunction;       // 동기화 테이블인데 null 이면 앱은 읽기만
  final List<String> trackedPrevious; // 변경 전 값을 함께 보낼 컬럼
}
// sync/local_store.dart
abstract interface class LocalStore {
  QueryExecutor get executor;
  SyncEngine get sync;
  Future<void> close();
}

// sync/sync_engine.dart
enum SyncPhase { off, connecting, online, offline, failed }
// SyncState: SyncPhase phase, bool hasSynced, DateTime? lastSyncedAt, int pendingRecords, bool isUploading,
//            String? ownerId, bool isSuspended
abstract interface class SyncEngine {
  Stream<SyncState> watchState();         // 구독하면 현재 상태부터
  Future<void> connect(SyncBackend backend); // 주인이 다르면 먼저 비움. 같은 계정이면 다시 불러도 안전
  Future<void> disconnect();              // 데이터와 큐는 유지
  Future<int> pendingRecords();
  Future<bool> flush(Duration timeout);   // 다 보냈으면 true
  Future<bool> endSession({required UnsentPolicy unsent, bool forgetRejections}); // discard | hide | abort. 비웠으면 true
  Stream<List<SyncRejection>> watchRejections();
  Future<void> dismissRejections(Set<String> recordIds); // 사용자가 확인한 기록을 지움
  Future<void> restart();                 // [다시 시도]
}

// sync/sync_backend.dart
enum MutationKind { put, patch }
// SyncMutation: String id, MutationKind kind, Map<String, Object?> data, Map<String, Object?> previous
enum MutationStatus { applied, ignored, rejected }
// MutationResult: String id, MutationStatus status, String? reason
enum UploadFailure { retry, unauthorized, accountGone, badData, serverProblem } // UploadException 에 담아 던짐
abstract interface class SyncBackend {
  Uri get endpoint;
  String get userId;
  Future<String> accessToken({required bool refresh});
  Future<List<MutationResult>> upload(String function, List<SyncMutation> mutations); // 최대 100건
}

// core/backend/sync_connection.dart — 세션 변화를 듣고 connect/disconnect. app.dart 가 시작
@Riverpod(keepAlive: true, retry: noRetry)
Future<void> syncConnection(Ref ref);

// features/shopping/domain
sealed class ShoppingListRef {} // DeviceList | GroupList(String groupId)
// ShoppingItem 에 String? assigneeId 추가
abstract interface class GroupShoppingRepository implements ShoppingRepository {
  Future<void> setAssignee(String id, String? userId);
}
final class ShoppingListGoneException implements Exception {}
// ShoppingLists: ShoppingListRef current, List<GroupListOption> groups, bool isLost
// GroupListOption: String groupId, String name, List<ListMember> members
abstract interface class ListDirectory {
  Stream<ShoppingLists> watch();
  Future<void> select(ShoppingListRef list);
}
// features/shopping/data
Future<ShoppingRepository> shoppingRepository(Ref ref, ShoppingListRef list);
final class DeviceListImporter {
  Stream<int> watchImportable(String groupId);
  Future<int> importTo(String groupId); // 새로 넣은 수
}

// features/groups/domain/group_repository.dart
// 삭제: refresh, watchRefresh, GroupRefresh. 추가:
Future<bool> waitUntil(bool Function(List<Group>) settled, {Duration timeout});
```

`DELETE` 는 만들지 않는다(soft delete 만 쓴다). 큐에 `DELETE` 나 읽기 전용 테이블의 변경이 있으면 버그이므로 테스트에서는 실패시키고, 앱에서는 종류만 로그로 남기고 완료 처리한다.

### 데이터 흐름

- **읽기**: 위젯 → Notifier → 선택한 목록의 Repository → 로컬 SQLite. 앱을 켤 때 인증을 기다리지 않고, `sync_owner` 가 있고 보관 상태가 아니면 그룹 목록을 바로 보인다.
- **쓰기**: Repository 트랜잭션 → 로컬 반영 + 큐 → 화면 갱신 → 연결되면 RPC → 완료 → 서버 상태 수신.
- **원격 변경**: Postgres → publication → PowerSync 서비스 → 로컬 → watch.
- **그룹 변경**: 온라인 RPC → 동기화 도착을 기다림 → 화면.

로그에는 오류 종류·SQLSTATE·건수만 남긴다. 항목 이름, 토큰, 요청 본문은 남기지 않는다. SDK 로그에 큐의 내용이 섞일 수 있으므로 앱이 만든 `Logger` 를 넘겨 종류만 출력한다.

### 서버 스키마

`shopping_items`

| 컬럼 | 타입 | 규칙 |
| --- | --- | --- |
| `id` | uuid PK | 앱이 만든 UUID v7 |
| `group_id` | uuid NOT NULL → `groups` | 인덱스. 불변 |
| `name` | text NOT NULL | 앞뒤 공백 없이 1~1,000 코드포인트. 앱은 100자(grapheme)와 1,000 코드포인트를 함께 검사 |
| `quantity` | text | 1~200 코드포인트 또는 NULL |
| `checked_at` | timestamptz | 서버 시각 |
| `assignee_id` | uuid → `profiles` | 지금 구성원만 |
| `updated_at`, `deleted_at` | timestamptz | 서버 시각 |

| 대상 | 규칙 |
| --- | --- |
| 앱 역할 | `shopping_items` 의 읽기·쓰기 권한이 **모두 없다.** 읽기는 PowerSync, 쓰기는 RPC. RLS 는 켜고 정책은 만들지 않는다 |
| `apply_shopping_changes` | 결정 4·5. `require_user()`, `search_path = ''`, `authenticated` 에만 실행 허용. 그룹당 살아 있는 항목 1,000개 |
| 구성원 트리거 | `group_members.deleted_at` 이 채워지면 그 사람이 맡은 항목의 담당자를 비움. 나가기·내보내기·그룹 삭제·계정 삭제를 한곳에서 처리 |
| `delete_account` | 혼자인 그룹을 닫을 때 항목 이름을 "삭제된 항목" 으로 바꾸고 수량을 비운 뒤 soft delete |
| publication | 이름은 `powersync` 여야 한다. `profiles`, `groups`, `group_members`, `shopping_items` 만. 초대와 시도 기록은 넣지 않는다. [연동 문서](https://docs.powersync.com/integration-guides/supabase-+-powersync) |
| `powersync_role` | `REPLICATION BYPASSRLS`, 위 4개 테이블의 SELECT 만. 마이그레이션은 **로그인 불가·비밀번호 없음**으로 만들고, 비밀번호는 환경마다 따로 넣는다 |

`00_permissions_test.sql` 에 함수 1개를 허용 목록으로 추가하고, publication 의 테이블 목록과 `powersync_role` 의 권한도 고정한다. 삭제된 행의 replica identity 는 하드 삭제를 하지 않아 기본값으로 충분하다(T1 에서 내보내기·삭제 표시 전파 확인).

### 로컬 스키마·동기화 규칙 변경

| 테이블 | 종류 | 컬럼(`id` 제외) |
| --- | --- | --- |
| `local_shopping_items` | localOnly | **변경 없음.** Dart 클래스 이름만 `LocalShoppingItems` 로 바꿈 |
| `local_shopping_copies` | localOnly (신규) | `item_id`, `group_id`, `new_id` |
| `shopping_items` | 동기화 (신규) | 서버와 같음. `uploadFunction: apply_shopping_changes`, `trackedPrevious: [checked_at]` |
| `groups`, `group_members`, `profiles` | 동기화, 읽기만 (신규) | `name` / `group_id, user_id, role` / `display_name` |
| `sync_owner` | localOnly (신규) | `account_id`, `is_suspended` |
| `sync_rejections` | localOnly (신규) | `account_id`, `record_id`, `table_name`, `kind`, `reason`, `data`(거부될 때의 행, JSON). id 는 계정과 항목 id 의 조합 |
| `cache_dismissed_imports` | localOnly (신규, 3c) | `dismissed_at`. id 는 그룹 id |
| `cache_current_list` | localOnly (신규) | `group_id`(NULL 이면 이 휴대폰), `is_lost`(보던 그룹이 사라져 바뀜). id 는 계정 id |
| `cache_groups`, `cache_group_members` | 삭제 | 3b |

- 새 접두사 `sync_*` 는 동기화 계층의 기기 전용 상태다. `clearServerCache()` 대상이 아니며 `lib/sync` 만 쓴다.
- 새 테이블 추가에는 SQL 마이그레이션이 필요 없다(stage-1 스파이크). `localOnly` 를 바꾸거나 `local_*` 정의를 없애지 않는다.
- 거부 기록은 큐 완료보다 **먼저** 쓴다. 계정과 항목마다 1행이라 다시 보내도 중복되지 않고, 추가와 그 뒤의 수정이 모두 거부돼도 한 건으로 보인다. `lib/sync` 가 장보기를 모르도록 이름·수량은 `data` 에 통째로 둔다.
- 서버 시각은 마이크로초 6자리 ISO 8601 로 온다. [Compatibility](https://docs.powersync.com/sync/advanced/compatibility) T1 에서 확인한 실제 값은 `2026-12-23T00:37:12.262787Z` 로 `Z` 가 붙어 있어 변환이 필요 없다.

### 로컬 개발과 CI

| 항목 | 선택 |
| --- | --- |
| 서비스 | `journeyapps/powersync-service:1.31.1` 로 고정. 공지된 1.32.x 는 2026-12-23 현재 Docker Hub 에 없다. `latest` 는 쓰지 않는다 |
| 저장소 | **별도 Postgres 컨테이너**(tmpfs). Postgres 저장소는 GA 이고 [기능 상태](https://docs.powersync.com/resources/feature-status), MongoDB 는 replica set 구성이 더 필요하다. [배포 구조](https://docs.powersync.com/maintenance-ops/self-hosting/deployment-architecture) Supabase DB 안에 두면 `db diff` 와 `db reset` 에 섞인다 |
| 네트워크 | Supabase CLI 의 Docker 네트워크에 붙어 DB 와 JWKS 를 컨테이너 이름으로 읽는다. 앱에는 `127.0.0.1:54380` 만 연다 |
| 설정 | `sslmode: disable` 은 YAML 키로 지정한다. 환경 변수는 `PS_` 로 시작해야 한다. [설정](https://docs.powersync.com/configuration/powersync-service/self-hosted-instances) |

- `tool/start_backend.sh`: Supabase 시작 → `powersync_role` 에 임의의 로컬 비밀번호 설정(커밋하지 않음) → 서비스 시작과 준비 확인 → `dart_defines.local.json` 에 `POWERSYNC_URL` 추가.
- `tool/reset_backend.sh`: PowerSync 정지 → `supabase db reset` → 다시 시작. `start_backend.sh` 는 PowerSync 저장소가 꺼져 있었으면 남은 옛 복제 슬롯을 지운다. 켜진 채로도 `supabase db reset` 은 성공하지만 역할과 슬롯이 새로 만들어져 서비스가 멈추므로 묶는다(T1).
- `POWERSYNC_URL` 이 없으면 `BackendConfig` 는 지금의 "서버 설정 없음" 과 같게 처리한다.
- **E1 을 포함한다**(T2, 약 1시간). `start_backend.sh` 가 끝날 때 임의 주소로 코드를 요청해 Mailpit 메일에 6자리 코드가 1개 있는지 본다. 없으면 `supabase_kong_nest` 와 `supabase_auth_nest` 를 한 번 재시작해 다시 확인하고, 그래도 없으면 이유와 함께 exit 1 로 끝낸다. 3단계는 이 스택을 훨씬 자주 켜고 끄므로 막아 둘 가치가 있다.
- **두 기기 시험에 시뮬레이터 2대는 필요 없다.** `flutter test test_backend` 는 호스트에서 실제 SQLite 와 SDK 를 쓴다. 한 프로세스에서 계정·DB 파일·엔진을 각각 2벌 만들고, 기기마다 작은 TCP 중계기(`network_switch.dart`)를 거치게 해 연결을 끊고 잇는다. 도착 순서를 정할 수 있어 충돌 결과가 매번 같다. 시뮬레이터는 1대로 화면만 확인한다.
- CI 는 기존 `backend` job 에 더한다. 이미지 크기와 늘어나는 시간은 **확인 필요**이며, 목표는 job 전체 15분 이내다. T1 에서 재고 넘으면 job 을 나눈다.

### 배포

| | **PowerSync Cloud Free (개발용 추천)** | 셀프호스팅 |
| --- | --- | --- |
| 비용 | $0. 월 2GB 동기화, 저장 500MB, 동시 접속 50, 인스턴스 2개 | 소프트웨어는 무료. 항상 켜진 서버(1 vCPU, 512MB 이상)와 저장소, TLS 필요 |
| 멈춤 | **1주 비활성이면 비활성화되고 다시 배포해야 한다.** | 직접 운영·업데이트 |
| 다음 단계 | Pro 월 $49 부터 | |

[가격](https://www.powersync.com/pricing) 멈추면 앱은 로컬로 계속 쓸 수 있고 "동기화에 문제가 있어요" 를 보인다. Supabase Free 도 7일 동안 활동이 적으면 멈출 수 있다. [Pausing](https://supabase.com/docs/guides/platform/free-project-pausing) 실제 사용자가 생기기 전(6단계)에 유료나 셀프호스팅을 정한다.

- 지역은 도쿄(`ap-northeast-1`)가 가장 가깝고 서울은 없다. 나중에 바꿀 수 없다. [Cloud instances](https://docs.powersync.com/configuration/powersync-service/cloud-instances)
- 순서는 항상 **서버(마이그레이션) → 스트림 → 앱**이다.
- **원격 DB, PowerSync 인스턴스, 스트림의 배포는 매번 사용자가 승인하고 직접 실행한다.** 비밀값은 CI 에 넣지 않는다.

## 사용자가 직접 준비할 것

T1~T16 에는 필요 없다. T17 에만 필요하다. 비밀번호는 대화나 파일로 전달하지 않는다.

1. stage-2 의 P2~P4(Supabase 개발 프로젝트, 도메인, 메일). AC27 에도 필요하다.
2. Supabase 대시보드의 **JWT signing keys** 화면에서 현재 키가 비대칭(ES256 또는 RS256)인지 확인한다. Legacy 이면 알려 주면 전환 절차를 안내한다.
3. [PowerSync](https://www.powersync.com/pricing) 에 가입하고($0) 도쿄 지역에 Development 인스턴스를 만든다.
4. 마이그레이션 배포를 승인한 뒤, Supabase SQL Editor 에서 `powersync_role` 에 로그인과 새 비밀번호를 설정한다.
5. PowerSync 대시보드에 Supabase 의 **Direct connection** 문자열을 넣고 사용자 이름과 비밀번호를 `powersync_role` 것으로 바꾼다. SSL 은 `verify-full` 그대로 둔다. [연결](https://docs.powersync.com/configuration/source-db/connection)
6. **Client Auth** 에서 "Use Supabase Auth" 를 켜고 비밀 칸은 비운다. `powersync/sync-config.yaml` 내용을 붙여 배포한다.
7. 인스턴스 주소를 `dart_defines.dev.json` 의 `POWERSYNC_URL` 에 넣는다.

## 작업 분할

예상은 앞 단계와 같은 기준으로 **사람이 할 때의 작업 크기**이며 실측이 아니다. 한 행이 커밋 하나다.

| ID | 작업 | 산출물 | 예상 |
| --- | --- | --- | --- |
| T1 | 스파이크(아래 표). 결과를 이 문서에 기록 | 임시 프로젝트, 문서 | 4h |
| T2 | 로컬 서비스, 시작·초기화 스크립트, E1 확인 | `powersync/`, `tool/`, `.gitignore` | 3h |
| T3 | 테이블, RPC, 트리거, 계정 삭제 보완, publication, 역할, pgTAP | `supabase/migrations`, `tests/database/04_shopping_test.sql`, `00_permissions_test.sql` | 4h |
| T4 | 스트림과 읽기 침투 시험 | `powersync/sync-config.yaml`, `test_backend/sync/read_access_test.dart` | 3h |
| T5 | `lib/sync`: 스펙 확장, 엔진, 업로드 큐, 주인·보관, 거부 기록. 가짜 서버로 테스트 | `lib/sync/**`, `test/sync/**` | 4h |
| T6 | `SupabaseSyncBackend`(토큰, 오류 분류), `syncConnection`(앱에는 아직 연결하지 않음) | `lib/core/backend/**`, 테스트 | 3h |
| T7 | 동기화 테이블, 그룹 장보기 Repository, 두 기기 도구와 충돌 시험 | `features/shopping/{domain,data}`, `test_backend/sync/conflict_test.dart` | 4h |
| T8 | 재연결·큐·계정 전환 시험, CI → **PR 3a** | `test_backend/sync/{queue,account}_test.dart`, `ci.yml` | 4h |
| T9 | 그룹 조회 전환, 캐시 삭제, 도착 대기 | `features/groups/{domain,data,presentation}`, `groups.stale` 을 보던 `qa_offline_session_test.dart` 수정 | 4h |
| T10 | 목록 선택과 사라진 그룹 처리 | `list_directory`, Notifier, 테스트 | 4h |
| T11 | 장보기 화면의 목록 전환, 안내 제거, 앱에서 연결 시작 | `shopping_list_screen.dart`, `list_switcher.dart`, `app.dart` | 3h |
| T12 | 상태 줄, 거부 목록, 접근성 | `sync_status_bar.dart`, `rejections_sheet.dart` | 4h |
| T13 | 로그아웃 경고, 세션 거부 시 보관, 계정 전환·삭제 → **PR 3b** | `features/auth/{data,presentation}` | 4h |
| T14 | 담당자 고르기와 표시 | `assignee_picker.dart`, 수정 시트 | 3h |
| T15 | 이 휴대폰 목록 가져오기 | `device_list_importer.dart`, `import_card.dart` | 4h |
| T16 | iOS E2E, 기존 E2E 회귀, README | `integration_test/sync_flow_test.dart` | 4h |
| T17 | 개발 서버 배포(사용자), AC27, 실제 기기 확인 → **PR 3c** | 결과 기록 | 3h |

합계 62h: 3a 29h, 3b 19h, 3c 14h.

### T1 결과 (2026-12-23, macOS)

설계를 바꿔야 하는 결과는 없었다. 기기 2대(SDK 2.6.5)와 로컬 서비스로 확인했다.

- 전파 0.1초 이내. 거부될 쓰기가 큐에 있는 채 내보내도 0.2초 안에 큐와 그 그룹의 행이 모두 사라졌다.
- PATCH 에는 실제로 바뀐 컬럼만 들어 있고 `previous.checked_at` 이 함께 왔다. `ignored` 뒤에는 로컬이 서버 값으로 돌아갔다.
- `disconnectAndClear(clearLocal: false)` 뒤 `local_*` 유지, 큐 0. 큐 번호는 처음으로 돌아가지 않는다.
- 로컬 JWT 는 ES256, `wal_level` 은 `logical`.
- E1: 컨테이너를 재시작하면 템플릿이 다시 연결되지만 **첫 메일 한 통은 여전히 기본 템플릿**이다. 시작 스크립트가 여러 번 보내 확인한다.
- 남은 확인: iOS 백그라운드 복귀(앱에서 연결을 켜는 3b), CI 시간(3a PR).

### T1 에서 확인할 것

| 확인 | 기대와 다르면 |
| --- | --- |
| 로컬 Supabase 옆에서 서비스가 뜨고 `wal_level` 이 `logical`, JWKS 에 ES256 키가 있음 | 키를 직접 만들어 `signing_keys_path` 로 지정한다 |
| 결정 3의 스트림이 검증을 통과하고, 내보내면 10초 안에 기기에서 행이 사라짐 | 조건을 JOIN 으로 다시 쓴다. 그래도 안 되면 **구성원 행을 물리 삭제하는 방식으로 2단계 스키마를 바꾸는 안**을 사용자에게 묻는다 |
| 큐에 거부된 쓰기가 있는 채 내보내진 기기가 완료 처리 뒤 정리됨 | 결정 4의 거부 처리를 다시 설계한다 |
| `disconnectAndClear(clearLocal: false)` 뒤 `local_*` 유지, 큐 0, drift watch 가 빈 목록을 냄 | 계정마다 DB 파일을 나누는 방식으로 바꾼다(T5·T13 영향 큼) |
| drift 의 UPDATE 가 바뀐 컬럼만 PATCH 로 남기고 `previous` 가 함께 옴 | 완료 삭제 예외를 빼고 단순한 삭제 우선으로 한다 |
| 서버 시각의 실제 문자열과 정렬 | 읽을 때 변환한다 |
| 실행 중인 서비스와 `db reset`·`db diff` 의 관계, 역할을 두 번 만들 때의 오류 | `reset_backend.sh` 순서를 고친다 |
| iOS 에서 앱을 5분 내렸다가 올렸을 때 10초 안에 다시 받음 | 앱 복귀 때 `connect()` 를 다시 부른다 |
| Ubuntu CI 에서 두 기기 시험과 걸린 시간 | job 을 나누거나 `main` 에서만 전체를 돌린다 |

## 완료 기준 (AC)

"로컬 스택" 은 `tool/start_backend.sh` 가 성공한 상태다. A 는 소유자, B 는 구성원, C 는 외부인이다. `<defs>` 는 `--dart-define-from-file=dart_defines.local.json`. "수렴" 은 두 기기의 `shopping_items` 전체 행이 같고 큐가 0 인 상태이며, 제한 시간은 재연결 뒤 10초다.

| ID | 기준 | 검증 방법(명령·입력) | 기대 결과(수치) |
| --- | --- | --- | --- |
| AC1 | 분석·포맷·코드 생성 | `flutter analyze`, `dart format --output=none --set-exit-if-changed lib test test_backend integration_test`, `dart run build_runner build` 뒤 `git status --porcelain` | 모두 exit 0, 문제 0, 출력 0줄 |
| AC2 | 전체 테스트(서버 없이) | `flutter test` | 실패 0, 건너뜀 0. `local_shopping_items` 스펙 변경 0 |
| AC3 | 스택 재현 | `tool/reset_backend.sh` 2회, `supabase db diff` | exit 0, 차이는 로컬 비밀번호를 위한 `powersync_role` 의 `LOGIN` 1줄뿐 |
| AC4 | 서버 규칙 | `supabase test db` | 실패 0. publication 테이블은 4개, `powersync_role` 권한은 SELECT 4개, 앱 역할의 `shopping_items` 권한 0 |
| AC5 | **읽기 침투** | `flutter test test_backend/sync/read_access_test.dart <defs>`: A·B 의 그룹에 항목 3개. C 가 동기화. B 를 내보낸 뒤 같은 토큰으로 새 DB 에서 동기화. 비로그인·서명이 틀린 토큰. C 가 REST 로 `shopping_items` 조회 | C 와 내보낸 B 에게 그 그룹의 항목·그룹·구성원·프로필 0행. 틀린 토큰은 401. REST 는 거부. 같은 조건의 A 는 3행 |
| AC6 | **쓰기 침투** | `flutter test test_backend/sync/write_access_test.dart <defs>`: C 와 내보낸 B 가 RPC 로 추가·수정·삭제·되살리기, B 가 다른 그룹의 항목 id 로 PUT, `group_id` 바꾸기, 다른 사람의 `user_id`, 테이블 직접 쓰기 | 8회 모두 `not_allowed` 이고 다른 `user_id` 는 요청 전체 거부, `group_id` 변화 0, 직접 쓰기 거부. A 의 데이터 변화 0 |
| AC7 | 나가면 사라짐 | B 가 온라인일 때, 오프라인일 때 각각 내보냄 | 온라인 10초 안에, 오프라인은 재연결 10초 안에 B 의 그 그룹 행 0. 다른 그룹과 `local_*` 변화 0 |
| AC8 | 온라인 전파 | A 추가 → B 체크 → A 수량 수정 | 각 변경이 상대 기기에 5초 안에 보임 |
| AC9 | **오프라인 재연결** | A 를 끊고 추가 3·수정 1·체크 1·삭제 1 → 앱의 DB 를 닫고 다시 열기 → 연결 | 끊긴 동안 로컬에 즉시 반영, 재시작 뒤 큐 유지, 재연결 뒤 수렴. 서버 행 수 일치, 중복 0 |
| AC10 | **필드 충돌** | `flutter test test_backend/sync/conflict_test.dart <defs>`: 두 기기를 끊고 결정 5의 각 행을 수정한 뒤 A→B, B→A 두 순서로 연결 | 표의 결과와 같음. 두 순서 모두 수렴. 다른 필드끼리는 손실 0 |
| AC11 | 삭제 충돌 | 같은 파일: 삭제 대 수정, 완료 비우기 대 체크 해제, 삭제 뒤 PUT 재전송, 실행 취소 | 삭제 유지 / 항목 유지 / 되살아남 0 / 복원 1. 두 기기 수렴 |
| AC12 | 틀린 시계 | A 의 `Clock` 을 2년 앞, B 를 2년 뒤로 두고 같은 필드를 수정 | 결과는 도착 순서만 따름. 서버의 `updated_at`·`checked_at` 은 서버 시각과 5초 이내 |
| AC13 | 재전송 | RPC 가 처리된 뒤 응답만 버리고 재시도(추가 1, 수정 1) | 항목 1개, 값 일치, 거부 0 |
| AC14 | **큐 막힘** | `flutter test test_backend/sync/queue_test.dart <defs>`: ① 내보내진 뒤 남은 쓰기 3개, 뒤이어 다른 그룹에 쓰기 1개 ② U+0000 이 든 이름 ③ 1,001번째 항목 ④ RPC 가 없는 서버를 흉내 냈다가 복구(실행 권한 오류 42501 의 분류는 단위 시험) | ① 거부 3건 기록, 뒤의 1개 반영, 큐 0 ② 제거하고 저장 ③ `limit_reached` 1건, 큐 0 ④ 없는 동안 큐 유지·`failed`·버린 쓰기 0, 복구 뒤 큐 0 |
| AC15 | **계정 전환** | `flutter test test_backend/sync/account_test.dart <defs>`: A 가 오프라인에서 쓰기 2개 → ① 버리고 로그아웃 → C 로그인 ② 비우기 직후 강제 종료를 흉내 내고 C 로그인 ③ 세션 거부 뒤 A 로 다시 로그인 ④ 세션 거부 뒤 C 로 로그인 | ①②④ C 에게 A 의 행 0, C 이름으로 올라간 변경 0 ③ 2개 전송. 모두 `local_shopping_items` 변화 0 |
| AC16 | 토큰 갱신 | `accessToken` 이 만료된 토큰을 먼저 주게 함. 네트워크가 끊긴 채 갱신 | 갱신 1회 뒤 연결. 끊긴 경우 로그아웃 0회 |
| AC17 | 구성원 변화 | B 가 맡은 항목 2개가 있을 때 B 나가기, 내보내기, 계정 삭제. 혼자인 소유자의 계정 삭제 | 담당자 0. 마지막 경우 그 그룹 항목의 원래 이름 0건 |
| AC18 | 그룹 조회 전환 | `flutter test test/features/groups test_backend/group_repository_test.dart <defs>` 와 `grep -rn -e "cache_groups" -e "cache_group_members" -e "GroupRefresh" lib` | 통과, grep 0건. 도착이 10초를 넘으면 오류가 아니라 안내 1개. 첫 동기화 전 `groups.empty` 0개 |
| AC19 | 목록 선택 | `flutter test test/features/shopping`: 결정 1의 각 행, 글자를 입력하던 중 그룹이 사라짐, 사라진 그룹에 추가 | 표와 같음. 다른 그룹으로 자동 전환 0회, 입력 글자 유지, 저장 0건 |
| AC20 | 가져오기 | 같은 명령: 항목 3개(삭제 1개 별도)로 2회 실행, 동시 2회, 중간 예외, 두 그룹, 큐를 버린 뒤 다시, 그룹에서 지운 뒤 다시 | 3, 추가 0, 0(되돌림), 그룹마다 3, 같은 id 3, 되살아남 0. 원본 4행의 모든 값 변화 0 |
| AC21 | 상태와 접근성 | 같은 명령: 결정 8의 각 상태, 글자 2배(320x568), `labeledTapTargetGuideline`, `androidTapTargetGuideline`, 큐가 3→2→1 로 줄어듦 | 상태별 문구 1개, 넘침 0, 위반 0. 숫자만 바뀔 때 새 안내 0회. 이 휴대폰 목록에서는 거부된 변경이 없으면 상태 줄 0개 |
| AC22 | 로그아웃 경고 | `flutter test test/features/auth`: 보낼 것 0·3, 취소, 버리기, 5초 안에 전송됨 | 0 이면 창 없음. 3 이면 "3개" 표시, 취소하면 세션·큐 유지, 버리면 큐 0. 전송되면 창 없이 로그아웃 |
| AC23 | 안내 제거 | `grep -rn -e "notShared" -e "공유되지 않아요" lib test integration_test` | 0건 |
| AC24 | iOS E2E | 전용 시뮬레이터 1대: `flutter test integration_test/sync_flow_test.dart -d <ID> <defs>`. 화면은 A, 같은 프로세스의 두 번째 DB 는 B. 그룹 만들기 → 가져오기 → B 가 체크 → A 화면 확인 → 연결 끊고 추가 → 재연결. 2단계 E2E 6개(실행 7회)도 다시 실행 | 8회 모두 exit 0. B 의 체크가 10초 안에 화면에 보이고, 재연결 뒤 B 의 DB 에 추가 항목 1개 |
| AC25 | 비밀값·계층·크기 | `git grep -nE "sb_secret_[A-Za-z0-9]\|eyJ[A-Za-z0-9_-]{20,}"`, `git ls-files 'dart_defines*' '*.env*'`, `import_rules_test.dart`, 생성 파일을 뺀 `lib` 의 `wc -l` | 0건, 0개, 위반 0(허용 목록 변경 0), 모두 250줄 이하 |
| AC26 | 메일 템플릿(E1) | 스택을 켠 채 `supabase/templates/code.html` 을 지웠다 다시 만들고 `tool/reset_backend.sh`, `flutter test test_backend/login_test.dart <defs>` | 스크립트 exit 0, 테스트 통과 |
| AC27 | 2단계의 AC27(실제 메일 + 개발 프로젝트) | [stage-2](stage-2.md) 의 방법 그대로 | 같은 기대값. 시점은 Q1 |
| AC28 | CI | PR 3개의 GitHub Actions | 두 job success, 저장소 비밀값 사용 0, `backend` job 15분 이내 |
| AC29 | 개발 서버 (**조건부**: 사용자 준비물) | 휴대폰이나 시뮬레이터 2대에서 `dart_defines.dev.json` 으로 로그인. 한쪽을 비행기 모드로 두고 추가 → 해제. 틀린 토큰과 C 의 동기화 범위는 `POWERSYNC_URL` 을 채운 뒤 `tool/check_dev_project.dart` 를 다시 실행해 확인 | 상대 화면에 10초 안에 표시, C 에게 0행. 준비물이 없으면 **미검증**으로 표시 |

화면 상태의 재실행 범위: 3a 는 AC1~AC17, AC25, AC26, AC28. 3b 는 AC1, AC2, AC15, AC18, AC19, AC21~AC23, AC25, AC28. 3c 는 전체.

## 리스크·안전

| 리스크 | 영향 | 대응 |
| --- | --- | --- |
| **스트림 조건 실수** | RLS 가 막아 주지 않으므로 다른 가족의 목록 노출 | 클라이언트 매개변수를 쓰지 않음, AC5 를 CI 에서 매번 실행, `sync-config.yaml` 변경은 reviewer 필수 확인 |
| 이전 계정의 큐가 다른 계정으로 올라감 | 남의 이름으로 기록, 개인 항목 노출 | `sync_owner`, 서버의 `user_id` 확인, AC15 |
| 재시도로 풀리지 않는 쓰기가 큐 앞을 막음 | 보내기와 받기가 모두 멈춤 | 결정 4의 표, AC14, 상태 줄의 오류 표시 |
| 정상 쓰기를 영구 오류로 잘못 분류해 버림 | 사용자 데이터 손실 | 서버가 항목별로 거부한 것과 값 오류만 버리고 기록을 남김. 나머지는 큐에 둠 |
| `local_*` 가 지워짐 | 사용자 데이터 영구 삭제 | `clearLocal: false`, 스펙 변경 금지, AC15·AC20 의 원본 검사 |
| Free 서비스가 1주 뒤 멈춤, 복제 슬롯이 남아 WAL 이 쌓임 | 동기화 중단, DB 용량 증가 | 멈춘 뒤 슬롯이 어떻게 되는지는 **확인 필요**. 재개할 때 `pg_replication_slots` 를 보고, 쓰지 않을 인스턴스는 삭제한다 |
| 오래 오프라인이던 기기의 옛값이 이김 | 이름·수량이 예전으로 돌아감 | 장보기에서는 수용. 금액을 다루는 4단계는 따로 정한다 |
| drift 통합이 beta | 업데이트 뒤 동작 변화 | 버전 고정, 두 기기 시험으로 회귀 확인 |
| 삭제 행이 계속 쌓임 | 첫 동기화가 느려짐 | 3단계에서는 지우지 않는다. 6단계 전에 양을 재고 정한다 |

되돌리기: 앱에서 `syncConnection` 을 시작하지 않으면 이 휴대폰 목록은 그대로 동작한다. 서버 변경은 추가뿐이라 2단계 앱과 함께 쓸 수 있다.

## 결정된 질문

2026-12-23 사용자가 모두 추천안으로 정했다. AC27 은 **개발 서버 배포와 3c 병합 전** 조건이다.

| # | 질문 | 선택지 | 추천 |
| --- | --- | --- | --- |
| Q1 | AC27(실제 메일 + 개발 프로젝트)을 언제까지 통과할까. 지금은 "3단계 구현 시작 전" | **A.** 그대로 둔다 / **B.** 로컬 구현을 먼저 하고, **개발 서버 배포와 마지막 PR(3c) 병합 전**으로 옮긴다 | **B.** 3a·3b 는 로컬에서 모두 검증되고, AC27 이 찾을 문제(메일, 대시보드 설정)는 동기화 설계를 바꾸지 않는다. 대신 실제 서버 문제를 늦게 알게 된다. 외부에 배포하지 않는 조건은 유지한다. 승인하면 stage-2 의 문구도 고친다 |
| Q2 | 그룹에 들어간 뒤에도 "이 휴대폰" 목록을 남기고 화면에서 고르게 할까 | **A.** 남기고 고른다 / **B.** 그룹이 생기면 그룹 목록만 보인다 | **A.** 개인 항목이 모르게 공유되지 않는다. 화면에 고르는 단계가 하나 늘어난다 |
| Q3 | 가져온 뒤 이 휴대폰의 원본을 남길까 | **A.** 남긴다 / **B.** 가져온 뒤 지울지 묻는다 | **A.** 잘못 가져와도 잃는 것이 없다. 같은 물건이 두 목록에 보이는 불편은 있다 |
| Q4 | 한 사람이 지우고 다른 사람이 고쳤을 때 삭제가 이기게 할까 | **A.** 삭제가 이긴다(완료 삭제 대 체크 해제만 예외) / **B.** 수정이 있으면 되살린다 | **A.** 지운 물건이 자꾸 되살아나는 것이 더 번거롭다. 예외는 "아직 사야 하는 것" 이 사라지는 일만 막는다 |
| Q5 | 개발용 동기화 서버를 어디에 둘까 | **A.** PowerSync Cloud Free, 도쿄 / **B.** 직접 운영 | **A.** 비용과 운영이 없다. 1주 쉬면 다시 배포해야 한다. T17 전까지만 정하면 된다 |
| Q6 | 담당자를 3단계에 넣을까 | **A.** 넣는다(3c, 화면 3시간) / **B.** 서버 컬럼만 두고 화면은 미룬다 | **A.** 핵심 기능 목록에 있고 구성원 동기화가 이미 갖춰진다 |
