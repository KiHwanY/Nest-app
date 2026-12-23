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
