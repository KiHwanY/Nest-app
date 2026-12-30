# Stage 4 QA 보고서

## 4a

- 실행 일시: 2026-12-30 17:13 ~ 17:20
- 환경: Flutter 3.50.1 / Dart 3.14.0 / macOS 26.6 / Supabase CLI 3.7.0, 로컬 Supabase·PowerSync(Docker). 원격에는 접속하지 않았다
- 커밋 기준: 미커밋 작업 트리(`d5829f8` 위) + QA 가 더한 시험 1개 파일. 앱·서버·설정 코드는 고치지 않았다
- 4a 는 화면이 없다. 오프라인·두 기기 시나리오는 화면만 없는 기기(앱과 같은 DB·엔진·업로드 코드)로 실행했고, 끊김은 TCP 중계기를 끊어 흉내 냈다

## 결과 요약

대상 22개(AC1~AC20, AC30, AC31): **통과 22 / 실패 0 / 미검증 0**(처음에는 AC30 실패). AC32 는 대기, AC21~AC29 는 4b·4c 에서, AC33 은 4c 에서 확인한다.

**전체 판정: 통과**(D1 수정 뒤 재확인, 아래). 처음 판정은 실패였다. 동작·서버 규칙·동기화의 결함은 찾지 못했다. AC30 의 비밀값 검색이 기대값 0건과 달리 1건이다. 걸린 것은 시험에 적은 가짜 값이고 실제 비밀값이 아니며, 4a 이전 커밋부터 있었다(D1).

## 상세

`<defs>` 는 `--dart-define-from-file=dart_defines.local.json`, "추가 시험" 은 `test_backend/sync/qa_stage4a_test.dart` 다.

| 기준 | 결과 | 실행한 것과 근거 |
| --- | --- | --- |
| AC1 분석·포맷·코드 생성 | 통과 | `flutter analyze` → `No issues found!`. `dart format --output=none --set-exit-if-changed lib test test_backend integration_test` → 261개 파일, 0 changed. `dart run build_runner build` 는 `lib` 를 건드리지 않으려고 작업 트리의 임시 복사본에서 실행: exit 0, `git status --porcelain` 0줄 |
| AC2 전체 테스트(서버 없이) | 통과 | `flutter test` → 483개 통과, 실패·건너뜀 0. `d5829f8` 대비 장보기 테이블 정의 파일과 `lib/sync` 의 차이 0줄 |
| AC3 스택 재현 | 통과 | `tool/reset_backend.sh` 2회 exit 0(12초, 13초), 회마다 복제 슬롯 1개(active). `supabase db diff` 의 차이는 `ALTER ROLE "powersync_role" WITH LOGIN;` 1줄 |
| AC4 서버 규칙 | 통과 | `supabase test db` → 269개 PASS. DB 조회: publication 6개, `powersync_role` 테이블 권한은 SELECT 6개뿐, `anon`·`authenticated` 의 새 테이블 3개 테이블·컬럼 권한 0, RLS 켜짐·정책 0. 마이그레이션 때 한 번만 도는 정리와 채우기는 아래 "마이그레이션 확인" |
| AC5 읽기 침투 | 통과 | `flutter test test_backend <defs>` 의 `sync/ledger_access_test.dart`: A·B 는 지출·송금 4행과 나간 사람 1행, 외부인과 내보낸 B(기존 토큰)는 두 테이블 0행(외부인은 자기 것만), 지어낸 매개변수로 범위 확장 불가, 비로그인 401, REST 읽기·쓰기 거부(공개 스키마 403, `private` 404) |
| AC6 쓰기 침투 | 통과 | 같은 파일: 외부인과 내보낸 B 의 추가·수정·삭제·되살리기 8회 모두 `not_allowed`, A 의 데이터 변화 0, 다른 그룹 id 로 PUT·`group_id` 변경 `not_allowed`, `kind` 변경 `invalid`, `created_by` 변경은 무시, 다른 `user_id` 는 `wrong_user`, 비로그인 RPC 401 |
| AC7 값 검사 | 통과 | `06_ledger_changes_test.sql`(82개): 기준의 값이 추가에서 모두 `invalid`, 행·revision 수 변화 0, `7000.0` → `7000`. 40명 허용·41명 거부. 추가 시험: 같은 틀린 값 10가지를 **수정**으로 보내도 모두 `invalid`, 행 변화 0 |
| AC8 한도 | 통과 | 같은 pgTAP: 살아 있는 행 9,999개에서 `applied` 1, `limit_reached` 2(추가 1, 되살리기 1) |
| AC9 나누기 | 통과 | `flutter test test/features/ledger/domain` → 13개 통과. 결정 3 의 표 4행, 금액 1~1,000 × 사람 1~20 의 20,000가지에서 합 = 금액, 차이 1원 이하 |
| AC10 정산 | 통과 | 같은 실행: 검산 예시 1·2, 송금 기록 뒤, 시드 고정 1,000묶음(합 0, 제안대로 보내면 모두 0, 송금 수 ≤ 남은 사람 − 1, 순서를 섞어도 같음) |
| AC11 부동소수 없음 | 통과 | 기준의 `grep -rnw` → 0건 |
| AC12 오프라인 재연결 | 통과 | `sync/ledger_conflict_test.dart` 첫 시험: A 를 끊고 추가 3·금액 1·내용 1·삭제 1·송금 1, 로컬 잔액 즉시 반영, DB 를 닫고 다시 열어 큐 7 유지, 연결 뒤 10초 안에 수렴, 두 기기의 잔액·제안 같음, 거부 0 |
| AC13 충돌 | 통과 | 같은 파일: 결정 5 의 행을 A→B, B→A 두 순서로 실행. 금액 대 금액은 먼저 닿은 값, 늦은 쪽 `conflict` 1건, 몫의 합 = 금액, 수렴. 빠져 있던 카테고리(대 카테고리, 대 내용), 낸 사람만 대 금액, 동시에 같은 지출 추가(2건 모두 남음)는 추가 시험에서 두 순서로 통과 |
| AC14 재전송 | 통과 | 같은 파일: 금액을 2번 고치고 응답만 버림 → B 가 고침 → 재시도. B 의 15,000 유지, 거부 0, 큐 0 |
| AC15 삭제 | 통과 | 같은 파일: 삭제 대 내용은 거부 0, 삭제 대 금액은 `deleted` 1(삭제가 먼저 닿은 순서), 삭제 뒤 PUT 재전송으로 되살아남 0, 실행 취소 복원 1, 수렴 |
| AC16 연 사이의 변경 | 통과 | `flutter test test/features/ledger/data` → 13개 통과. 금액 저장은 `LedgerEntryChangedException`·큐 변화 0, 내용만 저장하면 새 금액 유지, 그룹이 사라지면 `LedgerGoneException`·큐 변화 0. "그사이의 변경" 은 같은 DB 에서 먼저 고쳐 만든 것이다 |
| AC17 나간 구성원 | 통과 | `sync/ledger_member_test.dart`: 나가기·내보내기 뒤 잔액과 나갈 때의 이름 유지, 늦은 지출 `applied`, 다시 참여하면 `former_members` 0행, 계정 삭제 뒤 전에 나간 그룹까지 이름 교체. 추가 시험: 전에 나간 그룹·내보내진 그룹·속한 그룹을 가진 사람의 계정 삭제 전에 오프라인에서 적은 지출 3건이 모두 반영, 잔액 유지. `pg_dump`(`public`·`private`·`auth` 데이터)에서 그 사람의 이름 0건 |
| AC18 계정 전환 | 통과 | 같은 파일의 버리기·숨기기(세션 거부 때의 경로) 두 방식: 다음 계정에 앞사람 가계부 0행, 앞사람 서버에는 미리 올린 1건뿐. 추가 시험: 두 방식 모두 `local_shopping_items` 행 **값** 변화 0, 다음 계정 이름으로 올라간 변경 0 |
| AC19 큐 | 통과 | 같은 파일: 150건 중 거부 3건 기록(`ledger_entries`, `invalid`), 지출 72·장보기 75 반영, 큐 0 |
| AC20 성능(호스트) | 통과 | `sync/ledger_scale_test.dart`, 3회 측정: 10,000행 잔액 36 / 38 / 36ms(기준 200ms), 9,800행에서 100건 업로드 52 / 67 / 93ms(기준 3초) |
| AC30 비밀값·계층·크기 | 통과(재확인) | 비밀값 검색 처음 1건(D1) → 수정 뒤 0건(미추적 파일 포함 `git grep --untracked`). 나머지는 충족: `git ls-files 'dart_defines*' '*.env*'` 0개, `import_rules_test.dart` 2개 통과(허용 목록 변경 0), `lib/sync` 밖의 엔진 패키지 import 0, 생성 파일을 뺀 `lib` 최대 234줄 |
| AC31 업그레이드 | 통과 | 실제 `d5829f8` 코드로 DB 파일을 만들고 새 코드로 열었다(아래 "업그레이드 확인"). `sync/ledger_upgrade_test.dart` 도 통과 |
| AC32 CI | 대기 | PR 을 만든 뒤 확인 |
| AC21~AC29, AC33 | 대상 아님 | 화면 기준은 4b·4c 에서, 개발 서버는 4c 에서 확인 |

서버 시험 전체: `flutter test test_backend <defs>` → 추가 전 116개, 추가 뒤 120개 통과(2회 연속).

### 마이그레이션 확인 (AC4, 한 번만 실행되는 정리와 채우기)

`supabase db reset --version 20261224000200`(4a 직전) → 이전 RPC 로 데이터를 만듦 → `supabase migration up`(마이그레이션 3개 적용) → 전후의 `groups`, `shopping_items`, `group_members`, `profiles` 43행을 비교했다.

넣은 데이터: 열린 그룹 2개(하나에는 나간 사람, 내보낸 사람, 계정 삭제한 사람, 나갔다 다시 참여한 사람), 닫힌 그룹 3개(한 명이 나간 뒤 그룹 삭제, 혼자 나가기, 혼자인 소유자의 계정 삭제). 그룹마다 장보기 항목 3개(체크·삭제 포함).

| 확인 | 결과 |
| --- | --- |
| 닫힌 그룹 3개 | 이름 "삭제된 그룹", 항목 "삭제된 항목"·수량 NULL·삭제 표시. 원래 이름·내용 0건. 먼저 지운 항목의 삭제 시각 유지 |
| 열린 그룹 2개 | 그룹·항목·구성원 행 변화 0 |
| 구성원·프로필 | 변화 0 |
| `former_members` | 3행: 나간 사람·내보낸 사람은 지금 이름, 계정 삭제한 사람은 "탈퇴한 구성원". `id` = 구성원 id. 다시 참여한 사람과 닫힌 그룹은 0행 |

가계부 테이블은 이 마이그레이션에서 처음 생기므로 "전에 닫힌 그룹의 지출" 은 있을 수 없다. 이 절차는 저장소에 시험으로 넣지 않았다. 끝난 뒤 `tool/reset_backend.sh` 로 되돌렸다.

### 업그레이드 확인 (AC31)

`d5829f8` 의 임시 `git worktree` 에서 3c 코드의 기기로 DB 파일을 만들었다: 이 휴대폰 목록 3, 그룹 목록 3(올림) + 끊은 채 2, 서버에 올린 지출 1건을 이전 앱이 받은 상태. 그 파일을 새 코드로 열었다.

- 연결 전: `local_shopping_items` 3행과 `shopping_items` 5행의 값이 같음, 보내지 못한 변경 2, 먼저 받은 지출 1건이 `ledger_entries` 에 보임
- 같은 계정으로 연결 후: 서버 장보기 5행, 큐 0, 거부 0, `local_shopping_items` 값 변화 0

worktree 는 확인 뒤 지웠다. macOS 호스트에서 파일을 연 것이며 기기의 업그레이드 설치는 아니다.

## 결함

### D1 [경미] 비밀값 검색에 시험의 가짜 키가 걸린다 (AC30)

- 위치: `test_backend/check_dev_project_test.dart` 156행의 가짜 키 문자열(`sb_secret_` 뒤에 `x` 한 글자)
- 실제 비밀값은 아니다. secret key 가 들어오면 거부하는지 보는 시험의 입력이다. `d5829f8` 에서 검색해도 같은 1건이 나오므로 4a 가 만든 것이 아니다.
- CI 는 이 검색을 실행하지 않는다.

재현:

1. 저장소 루트에서 `git grep -nE "sb_secret_[A-Za-z0-9]|eyJ[A-Za-z0-9_-]{20,}"`

기대: 0건 / 실제: 1건

참고(고치지 않았다): 문자열을 `'sb_secret_' 'x'` 처럼 나눠 적으면 시험의 값은 같고 검색에는 걸리지 않는다. 고친 뒤에는 위 검색과 `flutter test test_backend/check_dev_project_test.dart <defs>` 만 다시 실행하면 AC30 을 판정할 수 있다.

**수정과 재확인**(개발자가 실행): 제안대로 나눠 적었다. 위 검색 0건, `flutter test test_backend` 120개 통과, `flutter analyze` 문제 0.

## 확인하지 못한 것

- AC32: GitHub Actions 두 job 의 성공과 `backend` job 15분 제한, Ubuntu 에서의 실행
- 화면에 관한 모든 것(AC21~AC29): 4b·4c
- 실제 기기의 네트워크 전환, 개발 서버(AC33)

## 추가한 테스트

- `test_backend/sync/qa_stage4a_test.dart` (4개): 카테고리·낸 사람 충돌과 동시 추가(AC13), 수정의 틀린 값(AC7), 계정 삭제 전의 늦은 지출과 서버 덤프의 이름 검색(AC17, `docker exec supabase_db_nest pg_dump` 사용), 계정 전환 뒤 이 휴대폰 목록의 값(AC18)
