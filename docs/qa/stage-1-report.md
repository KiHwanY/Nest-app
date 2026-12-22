# Stage 1 QA 보고서

- 실행 일시: 2026-12-22 11:53
- 환경: Flutter 3.50.1 / Dart 3.14.0 / macOS 26.6 / iPhone 17 시뮬레이터 (iOS 27.3)
- 커밋 기준: 미커밋 작업 트리 (HEAD `f60d36e`, 브랜치 `feature/stage-1-shopping-list`, 구현은 스테이징 상태)

## 결과 요약
통과 23 / 실패 0 / 미검증 1 (AC24 는 Android SDK 미설치). AC23 은 푸시 뒤 개발자가 확인해 갱신했다

결함 1건(경미, AC 판정에 영향 없음)을 발견했다. 아래 "발견한 결함" 참고.

## 상세
| 기준 | 결과 | 근거 |
| --- | --- | --- |
| AC1 분석·포맷 | 통과 | `flutter analyze` exit 0, `No issues found!`. `dart format --set-exit-if-changed` exit 0, 변경 0. QA 테스트를 추가한 뒤에도 같음(50개 파일) |
| AC2 전체 테스트 | 통과 | `flutter test` exit 0. 기존 48개 통과, QA 테스트 9개를 더한 57개 통과. 실패 0, 건너뜀 0 |
| AC3 코드 생성 재현성 | 통과 | 커밋 전이라 아래 "AC3 확인 방법" 으로 대신함. 생성 파일 8개가 바이트 단위로 같음 |
| AC4 스키마 일치 | 통과 | 테이블·컬럼·타입 차이 0, 실제 뷰의 `PRAGMA table_info` 일치, SQL DEFAULT 0, `quantity` 를 뺀 스펙은 차이 1건 |
| AC5 CRUD 와 watch | 통과 | 추가 3, 수정·체크·삭제 각 1 뒤 스트림 값 2건, 필드 일치, 스트림 오류 0 |
| AC6 재시작 후 유지 | 통과 | 닫고 같은 파일을 다시 열어 3건, 모든 필드와 순서 일치 |
| AC7 soft delete 와 복원 | 통과 | 원본 행 유지, `deleted_at` 이 Clock 값과 같음, 복원 뒤 체크 유지. 지정한 grep 0건 |
| AC8 `updated_at` | 통과 | 추가·수정·체크·삭제·복원 5회가 각 시각과 일치(UTC). 변화 없는 쓰기는 행이 그대로 |
| AC9 없는 항목 | 통과 | 4회 모두 `ShoppingItemNotFoundException`, 행 수 변화 0 |
| AC10 손상 행 격리 | 통과 | 2건 방출, 오류 0. 기존 테스트(`id` 만 있는 행)에 더해 `name` 만 NULL 인 행도 확인 |
| AC11 입력 검증 | 통과 | 지정 입력의 허용·거부가 기대와 같음. `" 우유 "` 가 DB 에 `우유` 로, 수량 `" "` 이 NULL 로 저장되는 것과 이모지 100개 저장을 확인 |
| AC12 정렬 | 통과 | `[C, B, A]` |
| AC13 업로드 큐 0 | 통과 | 쓰기 12회 뒤 `ps_crud` 0건. 시뮬레이터 앱의 DB 도 0건 |
| AC14 서버 의존 0 | 통과 | 지정한 grep 0건 |
| AC15 계층 규칙 | 통과 | `import_rules_test.dart` 2개 통과, 위반 0 |
| AC16 위젯: 상태 | 통과 | 진행 표시 1, `shopping.empty` 1, `shopping.error` 1, `shopping.retry` 탭 뒤 목록 표시 |
| AC17 위젯: 동작 | 통과 | 추가·공백 추가(저장 0회)·체크·수정·밀어서 삭제(스트림 3초 지연)와 실행 취소·비우기 3건과 취소·쓰기 실패 통과, 예외 0, SnackBar 5초 뒤 0개. 스크린 리더 사용 시에는 남음(아래 "관찰 사항") |
| AC18 위젯: 많은 항목 | 통과 | 1,000건 주입, 타일 50개 미만 |
| AC19 iOS E2E | 통과 | `shopping_flow_test.dart` exit 0 (34초). 다시 연 뒤 2건, 완료 1, `HttpClient` 생성 0회 |
| AC20 iOS 실제 재시작 | 통과 | 2개 추가 뒤 `simctl terminate` → `launch`. 전후 화면 캡처에 같은 2건이 같은 순서로 표시됨. 아래 "AC20 확인 방법" 참고 |
| AC21 스모크 | 통과 | `app_smoke_test.dart` exit 0 (20초), `shopping.screen` 1개 |
| AC22 파일 크기·잔여 코드 | 통과 | 생성 파일 제외 최대 151줄(`shopping_list_view.dart`). `HomeScreen`·`AppInfo` 0건 |
| AC23 CI | 통과 | 푸시 뒤 확인. PR #2 최종 커밋 `cb75156` 의 CI(run 50958340580)와 병합 커밋 `7b1095f` 의 `main` CI 모두 success |
| AC24 Android | 미검증 | Android SDK 미설치. 단계 문서의 조건에 따라 1단계 완료를 막지 않음 |

## AC3 확인 방법
- 작업 트리에서 `dart run build_runner build` 를 실행하고 `lib`, `test`, `integration_test`, `docs`, `pubspec.*` 의 해시를 전후 비교했다. 차이 0, `git status` 변화 없음.
- 캐시 영향을 없애려고 인덱스를 임시 폴더에 내보내 생성 파일 8개를 지운 뒤 다시 생성했다. 파일 목록과 내용이 스테이징 본과 같았다.
- 같은 사본에서 `flutter pub get --enforce-lockfile --offline`, 포맷, analyze, `flutter test`(48개)가 모두 통과했다. macOS 에서 실행한 것이라 Ubuntu CI 를 대신하지 않는다.

## AC20 확인 방법
- 앞선 통합 테스트가 끝나며 앱이 제거돼 빈 DB 에서 시작했다.
- 임시 진입점(저장소 밖)에서 실제 앱(`app.main()`)을 띄우고, 입력칸에 값을 넣은 뒤 추가 버튼을 눌러 `QA우유`, `QA계란` 을 넣었다. 입력칸의 값은 컨트롤러로 설정했으므로 **키보드 입력은 확인하지 않았다.**
- 그 뒤 `lib/main.dart` 로 다시 빌드해 덮어 설치하고, 실행 → 캡처 → `terminate` → `launch` → 캡처했다. 번들 ID 는 `dev.nest.nest`.
- 확인 뒤 시뮬레이터에 원래 있던 확인용 데이터(`두부`, 삭제된 `우유`)를 QA 시작 때의 백업으로 복원했다.

## 오프라인·충돌 시나리오
동기화가 없는 단계라 "로컬 전용 동작이 네트워크 없이 성공하는지" 로 대체했다.

- `sandbox-exec` 로 테스트 프로세스의 localhost 외 outbound 연결을 막고(`curl` 연결 실패로 차단 확인) `flutter test --no-pub` 를 실행해 57개가 통과했다. 실제 DB 의 생성·수정·삭제가 포함된다.
- **시뮬레이터 테스트(AC19~AC21)는 네트워크를 차단하지 않고 실행했다.** Mac 의 네트워크 설정은 바꾸지 않았다. 근거는 AC14, AC19 의 `HttpClient` 0회다.
- 재연결과 두 기기 충돌은 대상이 없다. 3단계에서 검증해야 한다.

## 재검수를 받지 않은 반영분 확인
- `add_item_bar.dart`: 저장 중 연속 탭은 저장 1회, 저장 중 새로 친 글자는 유지. 수량 칸에서 완료해 실패하면 두 칸 모두 유지.
- `shopping_list_view.dart`: 연속 삭제는 SnackBar 를 대체하고 실행 취소는 마지막 삭제만 되돌림. 삭제 실패·실행 취소 실패 경로 통과.
- `app_database.dart`: 동시 `close` 2회와 여는 중 provider 정리가 멈추지 않음. 손상된 DB 파일은 오류 상태가 되고, 파일을 치운 뒤 다시 시도하면 회복. 다시 시도 뒤의 쓰기도 목록에 반영.

## 발견한 결함
### D1 (경미) 삭제 직후 추가에 실패하면 실행 취소 수단이 사라진다
1. 항목을 밀어서 삭제해 "실행 취소" SnackBar 를 띄운다.
2. SnackBar 가 닫히기 전에 쓰기가 실패하는 상태에서 새 항목을 추가한다.

기대: 삭제의 실행 취소를 계속 쓸 수 있다. / 실제: "저장하지 못했어요" 가 SnackBar 를 대체해 "실행 취소" 버튼이 0개가 된다.

`add_item_bar.dart` 의 `clearSnackBars()` 가 원인이다. 휴지통 화면이 없어 사용자는 지운 항목을 되살릴 수 없다. 가짜 Repository 를 쓴 임시 위젯 테스트로 1회 확인했다(결함을 통과 조건으로 고정하지 않으려고 테스트는 남기지 않음). 체크 실패도 같은 방식으로 SnackBar 를 지우지만 실행해 보지는 않았다.

## 실패 재현 절차
실패한 기준 없음.

## 관찰 사항 (AC 판정에 영향 없음)
- 설계의 "화면" 표는 `persist: false` 를 지정하라고 하지만, 구현은 스크린 리더 사용 시 SnackBar 를 유지한다. 의도한 변경이면 단계 문서에 반영이 필요하다.
- "다시 시도" 를 열린 DB 에서 부르면 이전 DB 가 닫히기 전에 새 DB 를 열어 PowerSync 가 `Multiple instances` 경고를 낸다(테스트 로그 3회). 기존·QA 테스트에서 오작동은 없었다.
- 통합 테스트를 시뮬레이터에서 실행하면 앱이 제거돼 앱 데이터가 지워진다. 남겨야 할 데이터가 있는 기기에서는 주의해야 한다.

## 추가한 테스트
- `test/features/shopping/data/shopping_repository_qa_test.dart` (6개: 손상 행, 저장값, DB 수명 주기, 손상 파일 회복)
- `test/features/shopping/presentation/shopping_list_qa_test.dart` (3개: 저장 중 추가, 실패 시 입력 유지, 연속 삭제)

## QA 이후 조치 (개발자 기록, QA 재검증 아님)
- D1 수정: 추가 실패는 SnackBar 대신 입력칸 아래에 표시하고, 체크 등 다른 쓰기가 실패해 SnackBar 가 바뀌어도 "실행 취소" 버튼을 유지한다. 회귀 테스트 1개를 추가했다.
- 단계 문서의 `persist` 설명을 구현에 맞췄다.
- 수정 뒤 `flutter analyze` 0건, `flutter test` 58개 통과, iOS `shopping_flow_test.dart` 통과. 스모크와 AC20 은 다시 실행하지 않았다.
