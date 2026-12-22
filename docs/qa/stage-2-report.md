# Stage 2 QA 보고서 (PR 2a: 서버 권한 규칙 + 이메일 코드 로그인)

- 실행 일시: 2026-12-22 18:38 ~ 18:48 (재검증)
- 환경: Flutter 3.50.1 / Dart 3.14.0 / macOS 26.6 / 전용 iOS 시뮬레이터 "Nest Test"(iOS 27.3, iPhone 17) / Supabase CLI 3.7.0, 로컬 스택(Docker)
- 커밋 기준: `c3fb930` + 미커밋 작업 트리. 검증 전후로 `docs/qa/` 밖의 변경·신규 파일 내용은 같다(해시 비교).
- 범위: `docs/stages/stage-2.md` 의 2a(T1~T7). 2b(T8~T12)는 범위 밖.

## 결과 요약

통과 23 / 실패 0 / 미검증 1 (AC26, 커밋 후 확인) / 범위 밖 4 (AC19, AC24, AC27, AC28)

로컬 검증에서 병합을 막을 문제는 없다. 병합 전에 새 커밋의 CI 두 job 통과를 확인해야 한다(AC26).
참여 응답 유실 시 재시도 흐름이 설계 문서와 다른 점 1건은 아래 "발견 사항" 에 적었다.

## 상세

| 기준 | 결과 | 근거 |
| --- | --- | --- |
| AC1 분석·포맷 | 통과 | `No issues found!`, format 94개 파일 변경 0 |
| AC2 전체 테스트 | 통과 | `flutter test` 108건 통과, 건너뜀 0 |
| AC3 마이그레이션 재현 | 통과 | `supabase db reset` 2회 exit 0, `db diff` "No schema changes found" |
| AC4 서버 규칙 | 통과 | `supabase test db` Files=4, Tests=96, PASS |
| AC5 외부인 읽기 | 통과 | `access_test`: C 의 직접·중첩 조회에 A·B 의 행 0 |
| AC6 직접 쓰기 | 통과 | `access_test`: 4테이블 직접 쓰기 모두 거부, 데이터 변화 0 |
| AC7 비로그인 | 통과 | `access_test`: 테이블 조회와 RPC(새 `register_invite_attempt` 포함) 거부 |
| AC8 함수 권한 | 통과 | `00_permissions_test.sql`: 허용 목록에 `register_invite_attempt` 반영, 차이 0 |
| AC9 소유자 전용 RPC | 통과 | `01_groups_test.sql` |
| AC10 초대 수명 | 통과 | `02_invites_test.sql`, `concurrency_test`(정원·횟수 초과분 거부) |
| AC11 추측 제한 | 통과 | `access_test`, `concurrency_test`, 직접 HTTP 재현. 아래 "AC11 재현" |
| AC12 동시 참여 | 통과 | `concurrency_test`: 횟수는 `joined` 1 + `invalid` 4, 정원은 `joined` 1 + `group_full` 4 |
| AC13 재시도 안전 | 통과 (수치 기준) | 같은 id 의 `create_group` 5회 동시에 그룹 1. 직접 HTTP 로 `accept_invite` 2회: 첫 번째 `joined`, 두 번째 `attempt_required`, `used_count` 1. 아래 "발견 사항" |
| AC14 내보내기 | 통과 | `qa_stage2a_test`: 기존 토큰 조회 0행, 기존 코드 `invalid`, 멤버 행 1개에 `deleted_at` |
| AC15 소유자 불변식 | 통과 | `01_groups_test.sql`, `concurrency_test`(삭제·참여·탈퇴 동시 5회) |
| AC16 계정 삭제 | 통과 | `03_account_test.sql`, `qa_stage2a_test`: 승계, 조회 0행, RPC `not_authenticated`, 재가입은 새 id |
| AC17 로그인 | 통과 | `login_test`: 코드 1개·링크 0, 성공 1, 틀린 코드·재사용 403, 60초 내 재요청 429 |
| AC18 세션 저장 위치 | 통과 | `auth_flow_test`: 앱 컨테이너에서 refresh token 0건. `qa_reinstall_test` seed 후 앱이 시뮬레이터에 없음을 확인, check 에서 Keychain 세션 1개가 남아 있었으나 로그아웃 상태였고 옛 키는 삭제됨 |
| AC19 캐시 격리 | 범위 밖 | 그룹 캐시는 2b |
| AC20 만료 토큰 오프라인 시작 | 통과 (2a 범위, 대체 방법) | `qa_offline_session_test`. 아래 "AC20 방법". 그룹 캐시 1건 항목은 2b |
| AC21 인증 장애 격리 | 통과 | `account_screen_test` (`flutter test` 에 포함) |
| AC22 실패 UI | 통과 (2a 범위) | `account_screen_test`, `account_failure_qa_test`. `notAllowed` 와 그룹 변경은 2b |
| AC23 입력 검증 | 통과 (2a 범위) | `auth_values_test`: 표시 이름 공백·길이·이모지·숨은 문자. 그룹 이름과 초대 코드 입력은 2b |
| AC24 iOS E2E | 범위 밖 | `group_flow_test.dart` 는 2b. 1단계 E2E 2개(`shopping_flow_test`, `app_smoke_test`)와 2a 의 `auth_flow_test` 는 각각 통과 |
| AC25 비밀값·계층 | 통과 | `git grep --untracked` 로 AC 의 패턴 검색: 이전 보고서 본문 2줄만 해당했고, 이 보고서로 교체한 뒤 0건. 추적·미추적 `dart_defines*`·`.env`·`supabase/.temp` 0개, `test/architecture/import_rules_test.dart` 통과, `lib` 최대 200줄 |
| AC26 CI | 미검증 | 커밋 후 확인. 새 커밋이 없어 실행할 수 없다. 워크플로의 `secrets.` 참조는 0 |
| AC27 실제 메일 | 범위 밖 | T12 (2b), 3단계 전 필수 |
| AC28 Android | 범위 밖 | T12 (2b) |

### AC11 재현

테스트 코드를 거치지 않고 로컬 스택에 직접 HTTP 요청을 보냈다. 이전 절차(틀린 코드 30회 뒤 올바른 코드)를 두 요청 방식에 맞췄고, 시도 기록 수는 DB 에서 확인했다. "확인" 은 코드가 맞는지 판정된 횟수다.

| 방식 (틀린 코드 30회) | 확인 | 기록 | 그 뒤 올바른 코드 |
| --- | --- | --- | --- |
| 기록 후 `accept_invite` 에 `like.i*\` 필터 | 10 | 10 | 기록 `false`, `attempt_required`, 참여 0 |
| 두 요청 모두에 `like.i*\` 필터 | 10 | 10 | 기록 거부, `attempt_required`, 참여 0 |
| `accept_invite` 에 `Prefer: tx=rollback` | 10 | 10 | 기록 `false`, `attempt_required`, 참여 0 |
| 30개 동시 기록 후 필터 붙인 `accept_invite` 30개 | 10 | 10 | 나머지 20개 `attempt_required` |
| 기록 없이 `accept_invite` 직접 호출 | 0 | 0 | 30회 모두 `attempt_required` |
| 기록 요청을 필터 오류로 되돌리기 | 0 | 0 | 30회 모두 `attempt_required` |
| 두 요청에 `limit=0` | 0 (함수 미실행으로 판단) | 0 | - |

- 아래 세 방식은 확인이 0회라 기록이 없다. 그 뒤 올바른 코드를 정상 요청하면 참여되지만, 추측으로 얻은 정보가 없으므로 우회가 아니다.
- 61분 전으로 바꾸면 `joined`. 한도를 넘긴 뒤 기록 없이 보낸 맞는 코드와 틀린 코드의 응답은 완전히 같았다.
- `/graphql/v1` 은 `Only the following schemas are exposed: public` 으로 거부됐고 `pg_graphql` 확장은 설치돼 있지 않다. 개발·운영 프로젝트의 설정은 AC27 에서 확인해야 한다.

### 테스트의 회귀 감지

로컬 DB 함수만 임시로 바꿔 실행한 뒤 `supabase db reset` 으로 되돌렸다(`db diff` 차이 0, `test_backend` 19건 재통과).

| 바꾼 내용 | `test_backend` (access·concurrency) | pgTAP |
| --- | --- | --- |
| 확인과 기록을 `accept_invite` 한 요청에서 하는 처음 방식 | 실패 (필터 3건 + 생략·되돌리기 1건) | 실패 |
| `attempt_required` 검사만 제거 | 실패 (같은 4건) | 실패 (`02_invites_test` 39건 중 7건) |

## 발견 사항 (AC 실패로 세지 않음)

### 참여 응답이 유실된 뒤 `accept_invite` 만 재시도하면 `attempt_required` [권장, 늦어도 2b 에서]

단계 문서 화면 표는 "다시 시도할 때 기록 요청은 생략하고 `accept_invite` 만 같은 `member_id` 로 보낸다" 고 정했다. 그러나 참여가 커밋되면 서버가 해당 코드의 시도 기록을 지우므로 이 재시도는 거부된다.

1. A 가 그룹과 초대 코드를 만든다.
2. C 가 `register_invite_attempt(code)`, `accept_invite(member_id, code)` 를 호출한다(`joined`).
3. 응답을 못 받았다고 보고 `accept_invite` 를 같은 본문으로 다시 호출한다.

기대(문서): `already_member` / 실제: `400 attempt_required`

참여 자체와 횟수는 정상이다(`used_count` 1). 다시 기록한 뒤 호출하면 `already_member` 이고 그 기록도 지워진다. 2a 앱은 이 RPC 를 호출하지 않는다. 2b 에서 문서를 "`attempt_required` 면 기록부터 다시" 로 고치거나 서버 동작을 바꿔야 한다. 기존 pgTAP 은 항상 기록 후 호출해서 이 경로를 검사하지 않는다.

## 오프라인·동기화 시나리오

2단계에는 동기화가 없어 두 기기 동시 수정 충돌 시나리오는 해당 없음이다. 로컬 전용 동작으로 대체했다.

- `shopping_flow_test`: 장보기 목록이 서버 없이 동작하고 다시 열어도 남는다.
- `qa_offline_session_test`: 서버에 닿지 않는 상태에서 장보기 추가, 로그인 유지, 로그아웃 성공.

### AC20 방법 (단계 문서의 방법과 다름)

`supabase stop` 을 쓰지 않고 닿지 않는 주소(`http://127.0.0.1:1`)로 대체했다.

1. 실제 로컬 서버에 로그인하고 앱을 닫는다.
2. 저장 세션의 access token 을 만료된 가짜 JWT 로 바꾼다(refresh token 은 그대로).
3. 닿지 않는 주소로 다시 연다. 장보기 추가 성공, 로그인 유지, 세션은 만료 상태.
4. 원래 주소로 다시 연다. 세션이 갱신되고 `profiles` 조회 성공.
5. 오프라인 로그아웃 후 온라인으로 다시 열어도 로그아웃 상태이고 장보기 항목은 남는다.

## 이력

1차(2026-12-22 13:48, 통과 22 / 실패 2)

- AC11 [차단]: 확인과 기록이 한 요청이라, 결과가 `invalid` 일 때만 오류를 내는 필터로 기록을 되돌려 제한 없이 추측할 수 있었다. 두 요청으로 분리해 해결(이번에 확인).
- AC25 [경미]: 테스트의 가짜 키 문자열이 검색에 걸렸다. 문자열을 나눠 해결.
- 관찰: word joiner·한글 채움 문자만으로 된 이름이 저장됐다. 이제 서버가 `invalid_name` 으로 거부한다. 이번에 코드 포인트 U+0001~U+E01EF 를 하나씩 넣어 비교한 결과(단독, 글자 사이) 앱의 `cleanVisibleText` 와 서버 `private.clean_name` 의 결과 차이는 0건이다(길이 제한 차이는 비교 대상이 아님).

## 추가한 테스트 (1차에서 작성, 이후 개발자 수정 포함)

- `test_backend/qa_stage2a_test.dart` — AC14, AC16, 보이지 않는 이름 거부. AC11 검사는 `test_backend/access_test.dart` 로 옮겨졌다.
- `test/features/auth/presentation/account_failure_qa_test.dart` — AC22
- `integration_test/qa_offline_session_test.dart` — AC20
- `integration_test/qa_reinstall_test.dart` — AC18 재설치. `--dart-define=QA_PHASE=seed` 실행 후 `check` 실행. 값이 없으면 건너뜀
- `integration_test/support/account_app.dart` — 위 두 검사의 공용 도우미

이번 재검증에서는 저장소에 테스트를 추가하지 않았다.

---

# Stage 2 QA 보고서 — PR 2b (그룹·초대 화면)

- 실행 일시: 2026-12-23 00:22 ~ 00:37
- 환경: Flutter 3.50.1 / Dart 3.14.0 / macOS 26.6 / 전용 iOS 시뮬레이터 "Nest Test" / Supabase CLI 3.7.0, 로컬 스택(Docker)
- 커밋 기준: `47ab8f6` (`feature/stage-2b-groups`). 추가한 테스트 2개와 이 보고서만 미커밋이다.
- 범위: AC19, AC20(그룹 캐시), AC22~AC24, AC29~AC33, 다시 실행하는 AC1~AC4, AC25.

## 실행 환경에서 달랐던 점

`test_backend` 와 시뮬레이터 E2E 는 기존 로컬 스택이 아니라 **별도 QA 스택**에서 실행했다. 기존 스택에서는 메일 템플릿 마운트가 끊어져 로그인 메일에 코드가 없었기 때문이다(아래 "환경 문제").

- 저장소 밖에 `supabase/` 를 복사해 프로젝트 id 와 포트(기본값 + 1000)만 바꿨다. 마이그레이션과 템플릿은 같다.
- `dart_defines.local.json` 대신 주소와 Mailpit 주소만 바꾼 사본을 썼다. 검증 뒤 QA 스택과 사본은 삭제했다.
- AC3, AC4 는 기존 로컬 스택에서 실행했다.

## 결과 요약

통과 15 / 실패 0 / 미검증 2 (AC27, AC28: 사용자가 미루기로 승인) / PR 뒤 확인 1 (AC26)

제품 결함은 찾지 못했다. 테스트 빈틈 2건은 QA 테스트로 보강했고, 개발 환경 문제 1건이 남아 있다.

## 상세

| 기준 | 결과 | 근거 |
| --- | --- | --- |
| AC1 분석·포맷 | 통과 | `No issues found!`, format 변경 0 (테스트 추가 뒤 135개 파일) |
| AC2 전체 테스트 | 통과 | `flutter test` 추가 전 214건 통과·실패 0·건너뜀 0, 추가 뒤 222건 통과 |
| AC3 마이그레이션 재현 | 통과 | `supabase db reset` 2회 exit 0, `db diff` "No schema changes found" |
| AC4 서버 규칙 | 통과 | `supabase test db` Files=4, Tests=96, PASS |
| AC19 캐시 격리 | 통과 | `group_refresh_test` 의 "계정 격리" 5건. 망가뜨리기 검사에서 SQL 계정 조건 빈틈을 찾아 `group_cache_qa_test` 로 보강 |
| AC20 만료 토큰 오프라인 시작 | 통과 | `qa_offline_session_test` exit 0: 장보기 추가, 로그인 유지, 그룹 1개와 `groups.stale`, 원래 주소에서 `groups.stale` 0. 방법은 2a 와 같음 |
| AC22 실패 UI | 통과 | 변경 10종 x 2 = 20건, 두 번 탭 10건, 실행 취소 유지. "변경 성공·갱신 실패" 는 만들기만 검사하고 있어 이름 변경·내보내기·넘기기·삭제를 QA 테스트로 추가(참여는 직접 확인) |
| AC23 입력 검증 | 통과 | `group_values_test`, `visible_text_test`, 참여 시트에서 저장소 호출 0 |
| AC24 iOS E2E | 통과 (QA 스택) | 7회 모두 exit 0: `app_smoke`, `shopping_flow`, `auth_flow`, `group_flow`, `qa_offline_session`, `qa_reinstall` seed, check. seed 뒤 시뮬레이터에 앱이 없음을 확인 |
| AC25 비밀값·계층 | 통과 | 패턴 검색 0건, `dart_defines*`·`.env`·`supabase/.temp` 추적 파일 0, `import_rules_test` 통과, 생성 파일을 뺀 `lib` 최대 227줄 |
| AC26 CI | PR 뒤 확인 | 메인 세션이 확인 |
| AC27 실제 메일 | 미검증(승인됨) | T12 로 미룸. 3단계 구현 전 필수 |
| AC28 Android | 미검증(승인됨) | T12 로 미룸 |
| AC29 참여 흐름 | 통과 | `group_commands_test` 의 "참여". 요청 순서, 기록 `false` 뒤 수락 0회, 응답 유실 재시도, 계정 전환 |
| AC30 갱신 순서 | 통과 | `group_refresh_test` 의 "갱신 순서" 2건 |
| AC31 화면 상태·접근성 | 통과 | `groups_screen_test`, `group_screen_test`. "서버 설정 없음" 은 그룹 경로에서 검사가 없어 QA 테스트로 추가 |
| AC32 앱 구현과 실제 서버 | 통과 (QA 스택) | `group_repository_test` exit 0. `test_backend` 전체 20건도 통과. 기존 스택에서는 메일 문제로 실패 |
| AC33 만들기 재시도 | 통과 | 같은 ids, 이름을 고친 경우만 `rename_group` 1회 |

## 망가뜨리기 검사

저장소 밖 사본에서 한 곳씩 바꾸고 관련 테스트를 실행했다.

| 바꾼 내용 | 결과 (실패한 테스트 수) |
| --- | --- |
| 조회의 `account_id` 조건 제거 | 처음에는 0 (빈틈) → 보강 뒤 1 |
| 늦은 응답의 계정 확인 제거 | 1 |
| 로그아웃 때 그룹 캐시를 남김 | 3 |
| 갱신 때 이전 계정의 그룹 행을 남김 | 1 |
| 갱신 번호 비교 제거 | 1 |
| 기록이 `false` 여도 수락 | 1 |
| 요청 사이의 계정 확인 제거 | 1 |
| 만들기 제출마다 새 ids | 1 |
| 이름을 고친 재시도의 `rename` 생략 | 1 |
| 확인 창: 실패 뒤 버튼을 풀지 않음 | 5 |
| 확인 창: 두 번 탭 방어 제거 | 6 |
| 확인 창: 처리 중 닫기 허용 | 처음에는 0 (빈틈) → 보강 뒤 1 |
| 확인 창: 예상 밖 예외를 잡지 않음 | 0. 지금 `GroupsNotifier` 는 예외를 던지지 않는 방어 코드라 테스트를 추가하지 않음 |

## 직접 시도한 예외 상황

가짜 저장소(위젯)와 QA 스택(시뮬레이터, 임시 검사)으로 확인했다. 예외나 넘침은 없었다.

- 비행기 모드(닿지 않는 주소): 목록·상세에 오프라인 안내, 만들기·참여·코드 보기·삭제는 "인터넷에 연결한 뒤 다시 시도해 주세요". 다시 연결하면 안내가 사라짐
- 이미 나간 사람을 내보내기: 창이 닫히고 구성원 1명
- 틀린 코드 11개 연속: 1~10번째는 "코드가 틀렸거나 만료됐어요"(1, 10번째 확인), 11번째는 횟수 제한 안내
- 다른 곳에서 계정이 삭제된 뒤 만들기: 시트에 "로그인이 풀렸어요", 닫으면 로그인 화면, `cache_*` 0행
- 처리 중 참여 시트 닫기: 이동 없이 목록에 그룹이 나타남
- 처리 중 확인 창: 바깥 누르기와 뒤로 가기로 닫히지 않음
- 이름 변경 시트를 연 채 내보내짐, 없는 그룹 id, 상세에서 세션 만료, 320 폭·글자 2배의 30자 이름과 키보드

## 환경 문제

### E1. 브랜치를 전환하면 로컬 스택의 로그인 메일 템플릿이 끊긴다 [중, 개발 환경]

`supabase/templates/code.html` 은 파일 하나를 컨테이너에 마운트한다. git 이 파일을 새로 만들면 실행 중인 `supabase_kong_nest` 는 옛 파일을 가리켜 템플릿 요청이 404 가 된다. auth 가 캐시를 들고 있는 동안은 드러나지 않고, `supabase db reset` 처럼 auth 가 다시 시작하면 기본 메일(코드 0개, 링크 있음)이 간다.

1. 로컬 스택을 켠 상태에서 `code.html` 이 없는 커밋과 있는 커밋 사이를 전환한다.
2. `supabase db reset`
3. `flutter test test_backend <defs>`

기대: 통과 / 실제: `메일의 코드가 1개가 아니다`. `supabase_auth_nest` 로그에 템플릿 404.

해결: `docker restart supabase_kong_nest`(또는 로컬 스택 재시작). QA 는 직접 켜지 않은 컨테이너를 재시작하지 않았으므로 **이 문서를 쓰는 시점에도 기존 스택은 끊긴 상태다.** 재시작으로 풀리는지는 확인하지 않았다(새로 띄운 스택에서는 정상이었다).

## 관찰 (설계대로이며 결함으로 세지 않음)

- 만들기 응답을 잃은 뒤 시트를 **닫고 다시 열면** 새 ids 로 보낸다. 서버가 첫 요청을 처리했다면 같은 이름의 그룹이 2개가 될 수 있다.
- 삭제·나가기는 성공했는데 갱신이 실패하면, 목록에는 그 그룹이 "변경됐어요" 안내와 함께 남는다.

## 오프라인·동기화 시나리오

2단계에는 동기화가 없어 두 기기 동시 수정 충돌 시나리오는 해당 없음이다. 로컬 전용 동작(`shopping_flow`, `qa_offline_session`)과 저장소 두 개를 실제 서버에 붙인 `group_repository_test` 로 대체했다.

## 추가한 테스트

- `test/features/groups/data/group_cache_qa_test.dart` — AC19 (함께 속한 그룹의 이전 계정 사본)
- `test/features/groups/presentation/group_screen_qa_test.dart` — 처리 중 확인 창, AC22 갱신만 실패, AC31 서버 설정 없음
