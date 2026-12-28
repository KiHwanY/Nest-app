# Stage 3 QA 보고서

## 3a

- 실행 일시: 2026-12-23 10:58 (마지막 전체 재실행)
- 환경: Flutter 3.50.1 / Dart 3.14.0 / macOS 26.6 / Supabase CLI 3.7.0, PowerSync 서비스 1.31.1(로컬 Docker), iOS 시뮬레이터 "Nest Test"
- 커밋 기준: `28395cd` + QA 가 더한 시험 2개 파일(미커밋). 앱·서버·스크립트 코드는 고치지 않았다

## 결과 요약

대상 20개(AC1~AC17, AC25, AC26, AC28): **통과 18 / 실패 1(AC26) / 미검증 1(AC28)**

첫 검증에서 AC26 이 실패했다(D1). **수정 뒤 개발자가 AC26 절차를 3회 반복해 모두 통과했다**(아래 "D1 수정과 재확인"). 남은 것은 PR 에서 확인하는 AC28 이다.

통과는 서버·엔진·Repository 수준의 판정이다. 3a 앱은 동기화를 시작하지 않으므로(`syncConnection` 을 부르는 곳이 `lib` 에 없다) "화면에 보인다" 는 부분은 모두 3b/3c 에서 확인한다.

## 상세

아래에서 `<defs>` 는 `--dart-define-from-file=dart_defines.local.json`, "추가 시험" 은 `test_backend/sync/qa_stage3a_test.dart` 다.

| 기준 | 결과 | 실행한 것과 근거 |
| --- | --- | --- |
| AC1 분석·포맷·코드 생성 | 통과 | `flutter analyze` → `No issues found!`. `dart format --output=none --set-exit-if-changed lib test test_backend integration_test` → 0 changed. `dart run build_runner build` 는 `lib` 를 건드리지 않으려고 HEAD 의 임시 복제본에서 실행: exit 0, `git status --porcelain` 0줄 |
| AC2 전체 테스트(서버 없이) | 통과 | `flutter test` → 255개 통과, 실패·건너뜀 0(QA 시험 1개를 더한 뒤 256개). `local_shopping_items` 의 컬럼 5개와 `localOnly: true` 는 `main` 과 같다(Dart 이름만 변경) |
| AC3 스택 재현 | 통과 | `tool/reset_backend.sh` 2회 exit 0(21초, 16초). 각 회 복제 슬롯 1개(active). `supabase db diff` 의 차이는 `ALTER ROLE "powersync_role" WITH LOGIN;` 1줄 |
| AC4 서버 규칙 | 통과 | `supabase test db` → 159개 PASS. DB 조회: publication 테이블 4개(`profiles`, `groups`, `group_members`, `shopping_items`), `powersync_role` 테이블 권한 SELECT 4개, `anon`·`authenticated` 의 `shopping_items` 테이블·컬럼 권한 0 |
| AC5 읽기 침투 | 통과 | `flutter test test_backend <defs>` 의 `sync/read_access_test.dart`: 외부인·내보낸 사람 0행, 지어낸 매개변수로 범위 확장 불가, 틀린 토큰 401, REST 거부, 구성원은 3행 |
| AC6 쓰기 침투 | 통과 | 같은 실행의 `sync/write_access_test.dart`: 8회 `not_allowed`, 다른 `user_id` 는 `wrong_user`, 데이터 변화 0. 직접 쓰기 거부는 `read_access_test.dart` |
| AC7 나가면 사라짐 | 통과 | 추가 시험: 온라인·오프라인 각각 10초 안에 그 그룹의 항목·그룹·구성원·프로필 0행, 다른 그룹 항목과 `local_shopping_items` 행 값 변화 0 |
| AC8 온라인 전파 | 통과 | `sync/queue_test.dart`: 추가 → 체크 → 수량 수정이 각각 5초 안에 상대 DB 에 반영 |
| AC9 오프라인 재연결 | 통과 | `sync/queue_test.dart`: 추가 3·수정 1·체크 1·삭제 1, DB 닫고 다시 열기 뒤 큐 6 유지, 재연결 뒤 수렴, 서버 6행. 앱 재시작은 같은 프로세스에서 DB 를 닫고 여는 것으로 흉내 냈다 |
| AC10 필드 충돌 | 통과 | `sync/conflict_test.dart`: 결정 5의 각 행을 A→B, B→A 두 순서로 실행, 두 기기 수렴. 체크 시각 유지 등 서버 규칙은 `04_shopping_test.sql` |
| AC11 삭제 충돌 | 통과 | `sync/conflict_test.dart`(삭제 대 수정, 완료 비우기 대 체크 해제, 실행 취소). 기준의 "삭제 뒤 PUT 재전송" 은 이 파일에 없어 추가 시험으로 기기 2대에서 확인(되살아남 0) |
| AC12 틀린 시계 | 통과 | `sync/conflict_test.dart`: ±2년. 도착 순서를 따르고 서버의 `updated_at`·`checked_at` 이 서버 시각과 5초 이내 |
| AC13 재전송 | 통과 | `sync/conflict_test.dart`: 추가·수정의 응답을 버린 뒤 재시도, 결과 1개, 거부 0 |
| AC14 큐 막힘 | 통과 | `sync/queue_test.dart` ①~④. ① 거부 3건, 다른 그룹 쓰기 반영, 큐 0 ② U+0000 제거 ③ `limit_reached` 1건 ④ 함수가 없는 동안 `failed`·큐 유지. 42501 분류는 `supabase_sync_backend_test.dart` |
| AC15 계정 전환 | 통과 | `sync/account_test.dart` ①③④ 와 "비우기 전 종료". ②의 "비운 직후 종료"(데이터는 비고 주인 기록만 남음)는 추가 시험으로 확인. 다른 계정에 앞사람의 행 0, `local_shopping_items` 변화 0. `SyncConnection` + 실제 클라이언트의 로그아웃 → 다른 계정 로그인도 추가 시험에서 통과 |
| AC16 토큰 갱신 | 통과 | 처음부터 만료된 세션이면 갱신 1회(`test/core/backend/qa_expired_token_test.dart`, 가짜 인증 서버). 거부된 토큰 → 갱신 → 연결(`queue_test.dart`, 실제 서비스). 인증 서버가 끊긴 채 갱신 실패해도 로그아웃하지 않고 복구 뒤 업로드(추가 시험). 실제 서버가 발급해 만료된 토큰으로는 시험하지 않았다 |
| AC17 구성원 변화 | 통과 | 추가 시험: 담당 항목 2개인 B 의 나가기·내보내기·계정 삭제 뒤 A 의 DB 에서 담당자 0. 혼자인 소유자의 계정 삭제 뒤 DB 조회로 원래 이름·수량 0건, 모두 삭제 표시 |
| AC25 비밀값·계층·크기 | 통과 | `git grep` 0건, `git ls-files 'dart_defines*' '*.env*'` 0개, `flutter test test/architecture` 통과(허용 목록 변경 없음), 생성 파일을 뺀 `lib` 최대 242줄 |
| AC26 메일 템플릿(E1) | **실패** | 아래 D1. 스크립트는 exit 0, `login_test.dart` 실패(`메일의 코드가 1개가 아니다`). 처음 1회 + 반복 6회 = 7회 중 7회 실패 |
| AC28 CI | 미검증 (**PR 에서 확인**) | PR 이 없어 GitHub Actions 결과와 15분 제한은 확인하지 못했다. `ci.yml` 은 저장소 비밀값을 쓰지 않는다. Android 부분은 SDK 가 없어 미확인. 로컬의 같은 명령은 macOS 에서만 실행 |

## 결함

### D1 [차단] 시작 스크립트의 메일 확인이 코드 없는 기본 메일을 통과시킨다

- 위치: `tool/start_backend.sh` 의 `mail_has_code` (`grep -Eq '(^|[^0-9])[0-9]{6}([^0-9]|$)'`)
- 원인: 숫자 아닌 글자를 경계로 보기 때문에, 기본 확인 메일의 링크에 든 16진수 토큰(`…cd` + 숫자 6개 + `d…` 꼴)도 코드로 판정한다. 그러면 kong·auth 재시작이 실행되지 않는다.
- 빈도: 템플릿 연결이 끊긴 상태에서 받은 기본 메일 40통 중 **15통(37.5%)** 이 스크립트의 정규식에 걸렸다. 진짜 6자리 코드(`\b\d{6}\b`)는 0통. 최대 6통을 보내므로 대부분 6통 안에 하나가 걸려 거짓 통과한다.
- 영향: E1(브랜치 전환 뒤 코드 없는 로그인 메일)을 막지 못한다. 스크립트가 성공했다고 끝나지만 로그인할 수 없다.

재현:

1. 스택을 켠 상태에서 `supabase/templates/code.html` 을 다른 곳에 복사 → 원본 삭제 → 복사본을 같은 이름으로 다시 만든다(내용은 같고 파일만 새것).
2. `tool/reset_backend.sh`
3. `flutter test test_backend/login_test.dart <defs>`

기대: 스크립트가 끊김을 알아채 재시작하고 exit 0, 시험 통과.
실제: 스크립트 exit 0, kong 은 재시작되지 않음, 메일 제목이 `Confirm your email address`(코드 0개, 링크 있음), 시험 실패. kong 컨테이너의 템플릿 파일은 열리지 않고, auth 로그에 템플릿 404 가 남는다.

참고(고치지는 않았다): 같은 기본 메일 40통에서 단어 경계 검사는 0건이었으므로 `grep -Ew '[0-9]{6}'` 나 메일 제목 확인이 후보다. 고친 뒤에는 재시작 경로까지 포함해 AC26 을 몇 차례 반복해야 한다.

복구: `docker restart supabase_kong_nest supabase_auth_nest` 뒤 `tool/reset_backend.sh`. QA 뒤 이 방법으로 되돌렸고 `login_test.dart` 가 통과했다.

### D1 수정과 재확인 (개발자 실행, 2026-12-23)

- 메일 확인을 낱말 단위(`grep -Eqw '[0-9]{6}'`)로 바꿨다. 이것만으로는 고장을 알아채기만 하고 3회 모두 복구하지 못했다(exit 1). kong 과 auth 를 함께 재시작하면 auth 가 준비되지 않은 kong 에서 템플릿을 읽다 실패하고 10초 뒤에야 다시 읽는데, 스크립트가 그 전에 끝났다.
- 재시작한 뒤에는 최대 25번 보내 보도록 늘렸다. 위 재현 절차를 3회 반복해 모두 스크립트 exit 0(32초, 30초, 29초), `login_test.dart` 통과.
- 수정 뒤 전체: `flutter test test test_backend <defs>` 313개, `supabase test db` 159개 통과.

## 기준 밖에서 더 시도한 것

| 경우 | 결과 |
| --- | --- |
| 두 기기에 변경이 쌓인 채 5회 반복해 끊김(올리는 도중 다시 끊기, 중간에 앱 재시작 포함) | 수렴, 빠짐·중복·거부 0 |
| 350개 항목(추가·체크 120·삭제 40·수정)을 올리는 중에 반복해서 끊기 | 서버 350행, 두 기기 일치, 거부 0. 아래 관찰 1 |
| 내보내진 기기의 큐 150개 + 100건 경계를 넘는 수정 | 거부 150건(항목당 1건, 종류 `put`), 다른 그룹 쓰기 반영, 큐 0 |
| 내보내졌다가 다시 참여 | 목록이 중복 없이 복원, 담당자는 비어 있음 |
| 1단계(`7b1095f`)·2단계(`8d8fe4d`) 코드로 만든 DB 파일(150행, 체크 10, 삭제 5)을 현재 코드로 열기 → 로그인·동기화 → 로그아웃 → 다른 계정 → 다시 열기 | 두 파일 모두 `local_shopping_items` 행 값 변화 0, 큐 0, 이후 추가 정상. 임시 복제본에서 한 번 실행했고 저장소에는 넣지 않았다(macOS 호스트, 기기 업그레이드 설치는 아님) |
| 기존 E2E 회귀(3a 기준에는 없음): 시뮬레이터에서 파일 하나씩 `flutter test integration_test/<파일> -d <ID> <defs>` | `app_smoke`, `shopping_flow`, `auth_flow`, `group_flow`, `qa_offline_session`, `qa_reinstall`(seed, 앱 제거, check) 7회 모두 통과 |

### 관찰 (결함 아님)

1. 완료 항목의 `checked_at` 은 올라갈 때 서버 시각으로 바뀐다. 기기 값은 밀리초 단위라, 같은 밀리초에 체크한 항목끼리는 동기화 뒤 순서가 바뀔 수 있다(시험에서 반복문으로 체크했을 때 30회 중 일부). 두 기기의 순서는 서로 같고, 손으로 누르는 화면에서는 생기기 어렵다. 처음 작성한 추가 시험이 이 때문에 가끔 실패해 완료하지 않은 항목의 순서만 보도록 고쳤고, 고친 뒤 30회 연속 통과했다.
2. 인증 서버가 끊긴 동안의 토큰 갱신은 라이브러리의 내부 재시도 때문에 한 번에 약 12초 걸린다. 복구 뒤 연결까지 그만큼 늦을 수 있다. 3b 의 상태 표시와 재연결 시간 확인 때 고려한다.
3. 거부 기록의 `data` 는 보낸 값이 아니라 기록 시점의 로컬 행이다. 추가 뒤 오프라인에서 고친 이름이 담긴다(설계의 "거부될 때의 행" 과 일치).

## 확인하지 못한 것

- AC28: GitHub Actions 두 job 의 성공과 소요 시간, Ubuntu 에서의 두 기기 시험(**PR 에서 확인**), Android(SDK 없음)
- 화면에 관한 모든 것: 동기화 연결 시작, 상태 줄, 목록 전환, 로그아웃 경고, iOS 백그라운드 복귀 (**3b/3c 에서 확인**)
- AC18~AC24, AC29 는 3a 대상이 아니다 (**3b/3c 에서 확인**). AC27 은 개발 프로젝트가 필요하다
- 실제 만료된 서버 발급 토큰, 실제 기기의 네트워크 전환(시험은 TCP 중계기를 끊는 방식)

## 추가한 테스트

- `test_backend/sync/qa_stage3a_test.dart` (14개): 반복 단절, 100개 초과 큐, 내보내기·재참여, 담당자 정리, 삭제 뒤 재전송, 인증 서버 단절, 계정 전환. 계정 삭제 시험 1개는 `docker exec supabase_db_nest psql` 로 서버 행을 확인한다.
- `test/core/backend/qa_expired_token_test.dart` (1개): 처음부터 만료된 세션의 갱신 횟수

추가 뒤 전체 결과: `flutter test` 256개, `flutter test test_backend <defs>` 57개(연속 2회), `supabase test db` 159개 통과, `flutter analyze` 문제 0, 포맷 변경 0.

## 3b

- 실행 일시: 2026-12-24 12:01 ~ 12:26
- 환경: Flutter 3.50.1 / Dart 3.14.0 / macOS 26.6 / 로컬 Supabase·PowerSync(Docker, 시험 중 재시작하지 않음) / iOS 시뮬레이터 "Nest Test"
- 커밋 기준: `9e21bbc` + QA 가 더한 시험 2개 파일(미커밋). 앱·서버 코드는 고치지 않았다
- 동기화가 있는 단계이므로 오프라인 시나리오와 두 기기 시나리오를 실행했다. 충돌 정책(AC10~AC13)은 3b 재실행 범위가 아니지만 `test test_backend` 전체에 포함돼 함께 통과했다

### 결론

**병합해도 된다(AC28 은 PR 에서 확인).** 첫 검증(`9e21bbc`)의 차단 2건(D1, D2)은 `a61d510` 에서 고쳐졌고 12:32 ~ 12:38 에 다시 확인했다. AC 대상 10개 중 통과 9 / 실패 0 / PR 대기 1(AC28).

아래 AC 표의 출력과 통합 시험 표는 첫 검증 값이고, 다시 실행한 것은 "재확인" 에 적었다.

### AC 별 결과

`<defs>` 는 `--dart-define-from-file=dart_defines.local.json`.

| 기준 | 결과 | 실행한 것과 실제 출력 |
| --- | --- | --- |
| AC1 분석·포맷·코드 생성 | 통과 | `flutter analyze` → `No issues found!`. `dart format --output=none --set-exit-if-changed lib test test_backend integration_test` → 0 changed. 임시 복제본에서 `dart run build_runner build` → exit 0, `git status --porcelain` 0줄 |
| AC2 전체 테스트(서버 없이) | 통과 | `flutter test` → 290개 통과, 실패·건너뜀 0(QA 시험 추가 뒤 295개). 이 휴대폰 목록의 테이블 정의 파일은 `main` 과 차이 0 |
| AC15 계정 전환 | 통과 | `flutter test test_backend/sync/account_test.dart <defs>` → 5개 통과. 추가 시험에서 앱의 연결 코드로도 확인 |
| AC18 그룹 조회 전환 | 통과 | `flutter test test/features/groups test_backend/group_repository_test.dart <defs>` → 105개 통과. `grep` (`cache_groups`, `cache_group_members`, `GroupRefresh`) `lib` 0건. 늦은 도착 안내 1개와 첫 동기화 전 `groups.empty` 0개는 가짜 저장소 시험으로 확인 |
| AC19 목록 선택 | 통과 | `flutter test test/features/shopping` → 77개 통과. 추가 시험(실서버): 내보내지면 남은 그룹이 있어도 이 휴대폰 목록, 사라진 그룹에 추가하면 `ShoppingListGoneException` 이고 큐 0. 시뮬레이터: 입력하던 글자 유지 |
| AC21 상태와 접근성 | 통과 | 위 실행의 `sync_status_test.dart`. 320x568·글자 2배는 기존 시험이 "문제" 상태만 봐서 5개 상태를 추가로 확인: 상태별 문구 1개, 넘침 0, 탭 크기·라벨 위반 0 |
| AC22 로그아웃 경고 | 통과 | `flutter test test/features/auth` → 56개 통과. 실서버 추가 시험: 오프라인 3개 → 5초 넘게 기다린 뒤 3 반환(세션·큐 유지, 이어서 쓰기 가능) → 버리면 큐 0, 서버 0행. 1초 뒤 연결되면 0 반환하고 서버에 1행. 창의 "3개" 문구는 가짜 저장소 화면 시험, "1개" 는 시뮬레이터 `qa_offline_session` |
| AC23 안내 제거 | 통과 | `grep` (`notShared`, `NotShared`, `공유되지 않아요`) `lib test integration_test` 0건 |
| AC25 비밀값·계층·크기 | 통과(재확인) | 처음에는 D1 로 실패. 수정 뒤 `git grep` 0건, `git ls-files` 0개, `flutter test test/architecture` 통과, 생성 파일을 뺀 `lib` 최대 225줄 |
| AC28 CI | PR 대기 | 이번에 확인하지 않음 |

전체: `flutter test test test_backend <defs>` → 추가 전 348개, 추가 뒤 359개 모두 통과.

### iOS 통합 시험

`flutter test integration_test/<파일> -d <ID> <defs>` 를 한 파일씩 실행했다. 모두 exit 0.

| 파일 | 결과 |
| --- | --- |
| `group_flow`, `qa_offline_session` | 각 1개 통과 |
| `app_smoke`, `shopping_flow`, `auth_flow` | 각 1개 통과 |
| `qa_reinstall` (`QA_PHASE=seed` → 앱 제거 → `check`) | 통과. seed 시작 때 Keychain 세션 0개, check 시작 때 1개 |

### 백그라운드 복귀 (자동으로 확인함)

앱 화면으로 로그인·참여해 그룹 목록을 연 뒤, `xcrun simctl launch` 로 설정 앱을 앞에 두었다가 `dev.nest.nest` 를 다시 열었다. 그동안의 서버 변경은 호스트에서 소유자 토큰으로 `apply_shopping_changes` 를 불러 만들었다. 앱 프로세스 번호는 전후가 같았다(재시작 아님).

| 회차 | 앱이 멈춘 시간 | 끊김 | 복귀 뒤 새 항목이 보일 때까지 |
| --- | --- | --- | --- |
| 1 | 44초 | 없음 | 140ms, 상태 `online` |
| 2 | 314초 | 멈춘 동안 호스트 중계기에서 동기화 소켓을 끊음 | 4,552ms, 다시 연결 뒤 `online` |

수명 주기는 두 번 모두 `inactive → hidden → paused → hidden → inactive → resumed` 였다. 시뮬레이터에서 각 1회이며 실제 기기는 아니다. 호스트 스크립트가 있어야 도는 시험이라 저장소에는 넣지 않았다.

### 재확인 (`a61d510`, 2026-12-24 12:32 ~ 12:38)

| 대상 | 결과 |
| --- | --- |
| 분석·포맷 | `flutter analyze` → `No issues found!`, 포맷 변경 0 |
| AC2 | `flutter test` → 297개 통과 |
| AC21 (바뀐 기대값: 이 휴대폰 목록은 거부된 변경이 없으면 상태 줄 0개) | `flutter test test/features/shopping` → 84개 통과. 320x568·글자 2배에서 "내보냄 안내 + 거부 줄 + 입력칸" 조합을 더해 넘침 0, 탭 크기·라벨 위반 0 |
| AC22 | `flutter test test/features/auth` → 56개 통과 |
| AC23, AC25 | 0건, 통과 |
| 전체(실서버 포함) | `flutter test test test_backend <defs>` → 361개 통과 |
| 시뮬레이터 | `qa_removed_member`, `qa_offline_session`, `group_flow` 각 1개 통과 |

`qa_stage3a_test.dart` 의 한 시험은 제한 시간만 30초에서 90초로 늘었다. 안에서 30초씩 두 번 기다릴 수 있는 시험이라 타당하고, 검사 내용은 그대로다.

### 결함(첫 검증에서 찾음, 모두 해결)

#### D1 [차단 → 해결] `supabase_auth_repository.dart` 가 266줄이다 (AC25)

- 해결 확인: 캐시 부분을 `profile_cache.dart` 로 나눠 225줄과 65줄이 됐다. 로그아웃·이름 저장 시험이 통과한다.

- 고치기 전 `wc -l lib/features/auth/data/supabase_auth_repository.dart` → 266. `main` 은 203줄이었다. 생성 파일을 뺀 `lib` 에서 250줄을 넘는 파일은 이것뿐이다.
- AC25 의 기대값은 "모두 250줄 이하" 다.

#### D2 [차단 → 해결] 내보내진 사람은 거부된 변경을 볼 수 없다

- 해결 확인: 이 휴대폰 목록에도 거부된 변경이 있을 때 상태 줄 한 줄이 보인다. 아래 재현 절차를 담은 `integration_test/qa_removed_member_test.dart` 가 `거부 기록 1건, 상태 줄 1개, 목록 고르기 0개` 로 통과했다(고치기 전에는 상태 줄 0개로 실패). 임시 변형 시험으로 [보기] → "'이 휴대폰' 목록에 담기" 까지 눌러, "오프라인 우유" 가 이 휴대폰 목록에 생기고 상태 줄이 사라지는 것도 확인했다.
- 세션이 끊겨 숨긴 동안에는 거부 기록이 보이지 않는다(`powersync_sync_engine_test.dart`).
- 설계 문서의 "구현하며 바꾼 것(3b)" 과 AC21 기대값에 반영됐다.

- 설계 결정 4는 "내보내진 사람이 오프라인에서 적은 내용이 말없이 사라지지 않게" 거부 목록과 "이 휴대폰 목록에 담기" 를 둔다.
- 고치기 전에는 내보내지는 순간 화면이 이 휴대폰 목록으로 바뀌고(결정 1), 상태 줄은 그룹 목록에서만 그려진다(결정 8, `shopping_list_screen.dart` 의 `if (value.current is GroupList) const SyncStatusBar()`). 거부 목록을 여는 곳은 상태 줄뿐이다.
- 그룹이 하나뿐이면 목록 고르기도 없어져 **볼 방법이 전혀 없다.** 다른 그룹이 있으면 직접 그 그룹으로 바꿔야 보이며, 바꾸라는 안내는 없다.

재현(실서버, 시뮬레이터의 실제 앱 화면):

1. A 가 그룹을 만든다. B 는 앱에서 로그인하고 초대 코드로 참여해 그 그룹 장보기를 연다.
2. B 의 연결을 끊고 "오프라인 우유" 를 추가한다("오프라인 · 보낼 변경 1개" 표시).
3. A 가 B 를 내보낸다. B 의 연결을 잇는다.
4. B 화면에 "보던 그룹을 더 볼 수 없어 이 휴대폰 목록으로 바꿨어요" 가 뜬다. 10초를 더 기다린다.

기대: "보내지 못한 변경 1개" 를 볼 수 있다. 실제: `거부 기록 1건, 상태 줄 0개, 목록 고르기 0개`. 안내의 [확인] 을 눌러도 같다.

기존 시험이 놓친 이유: 거부 표시 시험은 모두 그룹 목록을 보는 상태를 가짜로 정해 두고 시작한다.

어떻게 고칠지(이 휴대폰 목록에도 거부 줄만 보이기, 안내에 [보기] 달기 등)는 결정 4와 8 중 무엇을 바꿀지의 문제라 개발자·설계에서 정한다.

[권장] 결함은 없다.

### 그 밖에 실제 서버로 확인한 것

| 상황 | 결과 |
| --- | --- |
| 온라인·오프라인에서 내보내짐(그룹 2개, 자동으로 고른 그룹) | 이 휴대폰 목록, 다른 그룹 전환 0회, 서버에 반영 0, 오프라인 추가분은 거부 기록 1건 |
| 버리고 로그아웃 → 다른 계정 | 기기의 **모든 SQLite 표**에서 버린 항목 이름 0건, 새 계정의 그룹·구성원·항목 0행 |
| 로그아웃, 세션 거부(보관 중) → 다른 계정 | 모든 표에서 앞 계정의 항목 이름·계정 id·그룹 id 0건, 첫 계정 서버 데이터 변화 0 |
| 위 모든 경우의 이 휴대폰 목록 | 1행 그대로 |

시험이 결함을 잡는지 임시 복제본에서 확인했다. "사라지면 남은 첫 그룹으로 전환" 을 넣자 내보내기 시험 2개가, "묻지 않고 버리기" 를 넣자 로그아웃 시험 1개가 실패했다.

### 확인하지 못한 것

- AC28: PR 의 GitHub Actions(**PR 대기**)
- 실제 기기의 백그라운드·네트워크 전환, Android
- 백그라운드에 있는 동안 access token 이 만료되는 경우(5분은 만료 전이다), 시스템이 앱을 종료한 뒤의 복귀
- 그룹 변경 결과가 10초 넘게 늦는 상황을 실서버로 만들기(가짜 저장소 시험만)
- 거부된 항목이 있는 채 내보내진 뒤 로그아웃하면 거부 기록(항목 이름 포함)이 같은 계정을 위해 기기에 남는 것으로 코드상 보인다. 다른 계정에는 보이지 않는 조건이 있다. 실행으로 확인하지 않았다
- AC20, AC24, AC27, AC29 는 3b 대상이 아니다

### 추가한 테스트

- `test_backend/sync/qa_stage3b_test.dart` (6개): 앱의 인증 저장소·연결 코드·목록 고르기·그룹 장보기를 함께 써서 내보내기, 오프라인 로그아웃, 5초 안 전송, 계정 전환
- `test/features/shopping/presentation/qa_stage3b_status_test.dart` (6개): 상태 5가지와 내보내진 뒤 화면의 320x568·글자 2배

D2 를 재현한 화면 시험은 고친 뒤 개발자가 `integration_test/qa_removed_member_test.dart` 로 저장소에 넣었다.

## 3c

- 실행 일시: 2026-12-24 13:08 ~ 13:23 (사용량 한도로 중단한 뒤 16:21 부터 보고서 작성. 그사이 HEAD 와 앱·서버 코드는 같다)
- 환경: Flutter 3.50.1 / Dart 3.14.0 / macOS 26.6 / 로컬 Supabase·PowerSync(Docker) / iOS 시뮬레이터 "Nest Test"
- 커밋 기준: `12957f3` + QA 가 더한 시험 3개 파일(미커밋). `lib`, `supabase`, `powersync` 는 고치지 않았다
- 동기화가 있는 단계이므로 오프라인 시나리오와 두 기기 시나리오를 실행했다

### 결론

**[차단] 결함 없음. [권장] 4건.** AC1~AC29 중 통과 26 / 실패 0 / 미검증 2(AC27, AC29: 준비물 대기) / PR 대기 1(AC28).

### AC 별 결과

`<defs>` 는 `--dart-define-from-file=dart_defines.local.json`. "전체 실행" 은 `flutter test test test_backend <defs>` 이며 QA 시험을 더하기 전 392개, 더한 뒤 402개가 모두 통과했다(실패·건너뜀 0).

| 기준 | 결과 | 실행한 것과 근거 |
| --- | --- | --- |
| AC1 분석·포맷·코드 생성 | 통과 | `flutter analyze` → `No issues found!`, 포맷 변경 0(QA 시험 포함 207개). 임시 복제본에서 `dart run build_runner build` → exit 0, `git status --porcelain` 0줄 |
| AC2 전체 테스트(서버 없이) | 통과 | `flutter test` → 324개(QA 시험 추가 뒤 326개) 통과. `shopping_items_table.dart` 는 `main` 과 차이 0 |
| AC3 스택 재현 | 통과 | `tool/reset_backend.sh` 2회 exit 0(각 14초). `supabase db diff` 는 `ALTER ROLE "powersync_role" WITH LOGIN;` 1줄 |
| AC4 서버 규칙 | 통과 | `supabase test db` → 159개 PASS. publication 4개, `powersync_role` SELECT 4개, 앱 역할의 `shopping_items` 테이블·컬럼 권한 0 |
| AC5 읽기 침투 | 통과 | 전체 실행의 `sync/read_access_test.dart` |
| AC6 쓰기 침투 | 통과 | 전체 실행의 `sync/write_access_test.dart` |
| AC7 나가면 사라짐 | 통과 | 전체 실행의 `sync/qa_stage3a_test.dart` |
| AC8 온라인 전파 | 통과 | 전체 실행의 `sync/queue_test.dart` |
| AC9 오프라인 재연결 | 통과 | 전체 실행의 `sync/queue_test.dart` |
| AC10 필드 충돌 | 통과 | 전체 실행의 `sync/conflict_test.dart`. 시트를 연 사이의 충돌은 아래 "요청받은 확인" 1 |
| AC11 삭제 충돌 | 통과 | 전체 실행의 `sync/conflict_test.dart`, `qa_stage3a_test.dart` |
| AC12 틀린 시계 | 통과 | 전체 실행의 `sync/conflict_test.dart` |
| AC13 재전송 | 통과 | 전체 실행의 `sync/conflict_test.dart` |
| AC14 큐 막힘 | 통과 | 전체 실행의 `sync/queue_test.dart`, `test/core/backend` |
| AC15 계정 전환 | 통과 | 전체 실행의 `sync/account_test.dart` |
| AC16 토큰 갱신 | 통과 | 전체 실행의 `sync/queue_test.dart`, `qa_expired_token_test.dart` |
| AC17 구성원 변화 | 통과 | 전체 실행의 `sync/qa_stage3a_test.dart` |
| AC18 그룹 조회 전환 | 통과 | 전체 실행의 `test/features/groups`, `group_repository_test.dart`. `grep` 0건 |
| AC19 목록 선택 | 통과 | 전체 실행의 `test/features/shopping` |
| AC20 가져오기 | 통과 | 전체 실행의 `drift_device_list_importer_test.dart`, `sync/import_test.dart` |
| AC21 상태와 접근성 | 통과 | 전체 실행의 `test/features/shopping`. 추가로 20명·이름 20자·그룹 이름 30자, 320x568, 글자 1배·2배에서 넘침 0, 탭 크기·라벨 위반 0. 이 검사는 글자가 잘리는 것은 잡지 않는다(R4) |
| AC22 로그아웃 경고 | 통과 | 전체 실행의 `test/features/auth` |
| AC23 안내 제거 | 통과 | `grep` 0건 |
| AC24 iOS E2E | 통과 | 파일 하나씩 8회 모두 exit 0: `sync_flow`(B 의 체크가 1,156ms 뒤 화면에 보임), `app_smoke`, `shopping_flow`, `auth_flow`, `group_flow`, `qa_offline_session`, `qa_reinstall`(seed, 앱 제거, check). 기준 밖의 `qa_removed_member` 도 통과 |
| AC25 비밀값·계층·크기 | 통과 | `git grep` 0건, `git ls-files` 0개, 계층 시험 통과, 생성 파일을 뺀 `lib` 최대 225줄 |
| AC26 메일 템플릿(E1) | 통과 | `code.html` 을 지웠다 다시 만들고 `tool/reset_backend.sh` exit 0, `login_test.dart` 2개 통과, `git status` 변화 없음. 1회 실행이며, 스크립트의 컨테이너 재시작 경로를 탔는지는 확인하지 못했다 |
| AC27 실제 메일 + 개발 프로젝트 | 미검증(준비물 대기) | Supabase 개발 프로젝트, 도메인, 메일이 없다 |
| AC28 CI | PR 대기 | 확인하지 않음 |
| AC29 개발 서버 | 미검증(준비물 대기) | 개발 프로젝트와 PowerSync 인스턴스가 없다 |

### 요청받은 확인

| 확인 | 결과 |
| --- | --- |
| 1. 수정 시트를 연 사이 상대가 이름·수량을 고치고, 이쪽은 담당자만 저장 | 실서버 두 기기, 이쪽이 온라인·오프라인인 두 경우 모두 이름·수량·담당자가 남고 두 기기와 서버가 같아졌다. Repository 의 `edit(base, assignee)` 를 직접 불렀고, 화면 쪽은 기존 위젯 시험(가짜 저장소)이 본다 |
| 2. 담당자가 그룹에서 나감 | 시뮬레이터의 실제 화면에서 내보낸 뒤 50ms 만에 "담당 아빠" 가 사라졌다. 오프라인에서 그 사람을 지정해 둔 경우도 재연결 뒤 담당자 0, 거부 0. 본인이 나가기를 누른 경우는 AC17 시험이 본다 |
| 3. 오프라인 가져오기 → 내보내짐 → 거부 → 담기 | 실서버에서 4개(같은 이름 2개, 완료 1개, 결합 이모지 1개) 모두 담아도 `local_shopping_items` 의 행 값 변화 0, 남은 거부 0. 가져온 뒤 그룹에서 이름을 고친 것은 새로 1개 담기고, 체크만 한 것은 늘지 않았다. 담기는 화면이 아니라 `addedItem` → `keepRejected` → `dismissRejections` 를 직접 불렀다 |
| 4. 가져오는 시간 | 시뮬레이터(디버그 빌드) 300개: 누른 뒤 안내까지 201ms, 상대 DB 도착까지 +74ms. 호스트 300개: 로컬 100ms, 전송 끝 167ms, 상대 도착 190ms. 호스트 999개: 277ms, 506ms, 532ms. 모두 로컬 서버이며 실제 망과 실제 기기는 아니다 |
| 5. 화면 | 안내(1배·2배), 목록 고르기, 가져온 뒤 목록, 담당자 고르기(1배·키보드·2배), 담당자 표시를 스크린샷으로 봤다. 어색한 곳은 R4 하나 |

오프라인에서 가져온 것과 쓴 것은 로컬에 바로 반영되고 재연결 뒤 상대에게 닿는다(AC9, AC24, 위 3).

### 결함

[차단] 없음.

#### R1 [권장] 안내 카드가 있는 긴 목록을 위로 올리면 화면이 튄다

1. 이 휴대폰에 가져올 물건이 있고 안내를 접지 않은 상태에서, 항목 80개인 그룹 목록을 연다.
2. 맨 아래로 내린 뒤 40px 씩 위로 올린다.

기대: 올린 만큼만 움직인다. 실제: 위에서 250px 지점에서 40px 올렸는데 163px 움직였다(123px 튐, 1회).

가짜 가져오기 저장소를 쓴 위젯 시험에서 확인했고 시뮬레이터에서 손으로 확인하지는 않았다. 원인은 코드상의 추정이다. 카드가 목록의 첫 항목이라 화면 밖에서 버려지고, 다시 만들 때 수를 새로 읽는 동안 높이가 0 이다(`import_card.dart`, `shopping_list_view.dart`).

#### R2 [권장] 담당자 칩을 다시 누르면 그사이 다른 사람이 바꾼 담당자를 덮는다

1. 담당자가 "엄마" 인 항목의 수정 시트를 연다.
2. 그사이 다른 사람이 "아빠" 로 바꾼다. 시트는 계속 "엄마" 를 보인다.
3. 골라져 있는 "엄마" 를 누르거나, "아빠" 를 눌렀다가 "엄마" 로 되돌리고 저장한다.

기대: 연 때와 같은 값이므로 쓰지 않는다("달라진 것만 저장"). 실제: "엄마" 를 써서 "아빠" 를 덮는다. 칩을 건드리지 않으면 덮지 않는다. 가짜 저장소 위젯 시험으로 두 방법 모두 확인했다.

#### R3 [권장] 가져온 완료 항목의 순서가 동기화 뒤에 바뀐다

1. 이 휴대폰에 가, 나, 다 순으로 적고 다, 가, 나 순으로 체크한다. 목록은 `나, 가, 다` 다.
2. 그룹으로 가져온다. 올리기 전에는 `나, 가, 다` 다.
3. 동기화가 끝나면 `다, 나, 가` 가 된다(실서버).

서버가 `checked_at` 을 받은 시각으로 정하기 때문이다(결정 5). 가져오기의 "원래 순서" 는 미완료 항목에만 지켜진다. 고치지 않는다면 문서에 적으면 된다.

#### R4 [권장] 글자 2배에서 긴 구성원 이름이 잘리고 칩 줄이 맞붙는다

시뮬레이터, 글자 2배, 담당자 고르기:

- 이름 20자 `가나다라마바사아자차카타파하가나다라마바` 가 칩에서 한 줄로 잘려 `…차카타파` 와 흐려진 `ㅎ` 까지만 보인다. 앞 14자가 같은 구성원은 구분할 수 없다.
- 칩 줄 사이에 간격이 없어 "없음", 긴 이름, "아빠·엄마" 세 줄의 테두리가 맞붙는다(`assignee_picker.dart` 의 `Wrap` 에 `runSpacing` 이 없다). 1배에서는 칩의 터치 여백 때문에 떨어져 보인다.

목록의 "담당 …" 표시는 1배에서 잘리지 않았다. 2배의 목록 표시는 보지 않았다.

### 수정과 재확인 (개발자 실행, 2026-12-24)

| 결함 | 처리 | 확인 |
| --- | --- | --- |
| R1 | 가져올 수를 카드가 아니라 목록이 읽는다 | 80개 목록을 40px 씩 올리는 위젯 시험. 고치기 전 코드에서는 실패 |
| R2 | 시트를 연 때의 담당자로 되돌리면 쓰지 않는다 | 위젯 시험. 고치기 전 코드에서는 실패 |
| R3 | 고치지 않고 [stage-3](../stages/stage-3.md) 의 "구현하며 바꾼 것(3c)" 에 적었다 | - |
| R4 | 긴 이름은 줄을 바꿔 끝까지 보이고, 칩 줄 사이를 띄웠다 | 20명 시험에 이름 잘림 검사를 더함(고치기 전 코드에서는 실패). 시뮬레이터 스크린샷으로 2배 화면 확인 |

고친 뒤 `flutter test test test_backend <defs>` 404개, `sync_flow_test.dart`, `qa_import_assignee_test.dart` 통과. 나머지 E2E 는 `12957f3` 때의 결과다. QA 에이전트가 다시 검증한 것은 아니다.

### 확인하지 못한 것

- AC27, AC29(준비물 대기), AC28(PR 대기)
- 실제 기기, Android, 실제 망에서의 가져오기 시간
- VoiceOver 로 직접 듣기(라벨은 위젯 시험만)
- 수정 시트가 열린 동안 담당자로 고른 사람이 내보내지는 상황
- 정원 20명을 실서버·시뮬레이터에서 보기(가짜 저장소 위젯 시험만. 시뮬레이터는 3명)
- 가져온 뒤 이 휴대폰의 원본 이름을 바꾸고 내보내져 담는 상황
- 새 시험이 결함을 잡는지 코드를 일부러 망가뜨려 보는 검사

### 추가한 테스트

- `test_backend/sync/qa_stage3c_test.dart` (8개): 시트를 연 사이의 충돌, 담당자 정리, 가져오기 뒤 내보내짐과 담기, 300·999개 시간과 순서, 완료 항목 순서(값을 출력만 함)
- `test/features/shopping/presentation/qa_stage3c_ui_test.dart` (2개): 20명·긴 이름, 320x568, 글자 1배·2배
- `integration_test/qa_import_assignee_test.dart` (1개, 통과): 300개 가져오기, 접은 뒤 목록 고르기에서 가져오기, 담당자 지정과 내보낸 뒤 화면

R1, R2 를 확인한 임시 시험은 저장소에 남기지 않았다. 스크린샷도 저장소에 넣지 않았다.
