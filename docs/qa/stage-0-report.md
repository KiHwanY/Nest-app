# Stage 0 QA 보고서

- 실행 일시: 2026-12-22 10:41
- 환경: Flutter 3.50.1 / Dart 3.14.0 / macOS 26.6 / iPhone 17 시뮬레이터 (iOS 27.3)
- 커밋 기준: 미커밋 작업 트리 (HEAD `4872526`, 브랜치 `feature/stage-0-foundation`, 구현은 스테이징 상태)

## 결과 요약
통과 12 / 실패 0 / 미검증 0 (AC11 은 PR 을 연 뒤 GitHub Actions 결과로 확인해 2026-12-22 갱신)

## 상세
| 기준 | 결과 | 근거 |
| --- | --- | --- |
| AC1 flutter analyze 0건 | 통과 | exit 0, `No issues found!` |
| AC2 단위·위젯 테스트 | 통과 | `flutter test` exit 0, 4개 통과, 실패 0 (ID 생성기 2, AppInfo 1, 홈 위젯 1) |
| AC3 코드 생성·재현성 | 통과 | 아래 "AC3 확인 방법" 참고. 생성 파일 4개 존재, 재실행 후 `git diff --exit-code` 0, 미추적 파일 0 |
| AC4 UUID v7 | 통과 | 1,000회 생성 테스트 통과: 정규식 일치, 고유, 생성 순서와 정렬 순서 일치 |
| AC5 홈 화면 위젯 | 통과 | `home.title` 1개, AppBar `Nest` 1개, `takeException()` null |
| AC6 실제 기기 실행 | 통과 | iPhone 17 시뮬레이터(iOS 27.3)에서 스모크 테스트 1개 통과, exit 0 (18초, Xcode 빌드 9.3초). 실행 후 작업 트리 변화 없음 |
| AC7 폴더 구조 | 통과 | 4개 경로 존재. `lib/` 루트 Dart 파일은 `main.dart`, `app.dart` 2개. 빈 폴더 없음 |
| AC8 파일 크기 | 통과 | 생성 파일 제외 7개, 최대 21줄 |
| AC9 비밀값 미포함 | 통과 | `git grep` 매치 0건. `.gitignore` 에 `.env`, `.env.*`, `*.env`, `dart_defines*.json` 있음 (`git check-ignore` 로 확인) |
| AC10 의존성 고정 | 통과 | `pubspec.lock` 이 인덱스에서 추적됨(커밋 전). 12개 모두 선언되고 해석 버전이 단계 문서 표와 같음. drift·동기화 엔진 패키지 0개. `flutter pub get --enforce-lockfile` exit 0 |
| AC11 CI | 통과 | 로컬 단계 모두 exit 0. GitHub Actions success: [PR 실행](https://github.com/KiHwanY/Nest-app/actions/runs/50947321705), [main 실행](https://github.com/KiHwanY/Nest-app/actions/runs/50951526126) |
| AC12 동기화 엔진 ADR | 통과 | 후보 7개. 비교표에 요구한 8개 항목이 모두 있음(표에서는 행이 항목, 열이 후보). 1순위 PowerSync + Supabase, 2순위 Firestore. 근거 링크와 확인일(2026-12-21) 포함. 링크 상태는 아래 "관찰 사항" 참고 |

## AC3 확인 방법
- 아직 커밋 전이라 "커밋 후 재실행" 은 **작업 트리에서 `dart run build_runner build` 를 다시 실행한 뒤 `git diff --exit-code`(스테이징 본과 비교)와 미추적 파일 0개 확인**으로 대신했다. 보고서 파일을 쓰기 전에 확인했다.
- 이 재실행은 캐시 때문에 출력 0개였다. 그래서 인덱스를 임시 폴더에 내보내고 생성 파일 4개를 지운 뒤 다시 생성했다. 7개 출력(중간 산출물 포함)이 나왔고, 4개 파일은 스테이징 본과 바이트 단위로 같았다.

## AC11 로컬 실행
인덱스를 내보낸 깨끗한 사본에서 `ci.yml` 의 명령을 같은 순서로 실행했다.

| 단계 | 결과 |
| --- | --- |
| `flutter pub get --enforce-lockfile` | exit 0 |
| `dart run build_runner build` | exit 0 |
| 생성 파일 비교 | `git add --intent-to-add` + `git diff --exit-code` 는 실행하지 않음. 생성 파일 4개 `cmp` 일치와 작업 트리의 미추적 파일 0개로 대신 확인 |
| `dart format --output=none --set-exit-if-changed lib test integration_test` | exit 0 (15개 파일, 변경 0) |
| `flutter analyze` | exit 0 |
| `flutter test` | exit 0, 4개 통과 |

- 생성 파일 4개는 생성 전에 지운 상태였다(CI 의 새 체크아웃은 커밋본이 있는 상태에서 생성).
- 로컬은 macOS, CI 는 `ubuntu-latest` 다. `actions/checkout`, `flutter-action`, 캐시 동작은 확인하지 못했다.
- `ci.yml` 은 `main` push 와 pull request 에서만 실행된다. 기능 브랜치를 push 하는 것만으로는 돌지 않으므로 PR 을 열어 확인해야 한다.

## 오프라인·충돌 시나리오
동기화가 없는 단계라 두 시나리오는 "로컬 전용 동작이 네트워크 없이 성공하는지" 확인으로 대체했다. 확인 범위는 제한적이다.

- `lib/` 에 HTTP·소켓·URL 사용이 없음을 검색으로 확인했다.
- 단위·위젯·스모크 테스트가 서버 없이 통과했다.
- Android 의 `INTERNET` 권한은 debug·profile 매니페스트에만 있고 main 에는 없다.
- **네트워크를 실제로 차단하고 실행하지는 않았다**(호스트 네트워크 설정을 바꾸지 않음).
- 로컬 DB 가 아직 없어 로컬 쓰기(생성·수정·삭제), 재연결, 두 기기 충돌은 대상이 없다. 1단계와 3단계에서 검증해야 한다.

## 실패 재현 절차
실패한 기준 없음.

## 관찰 사항 (AC 판정에 영향 없음)
- ADR 001 의 링크 34개 중 33개는 HTTP 200, `https://www.powersync.com/legal/overview`(라이선스 근거)는 404 다. 링크를 갱신할 필요가 있다. 링크 본문이 ADR 의 주장과 맞는지는 확인하지 않았다.
- 추적 중인 `WORK_LOG.md` 의 작업 디렉터리 항목에 사용자 홈 절대 경로가 들어 있고, 저장소가 공개다. 공개를 원하지 않으면 조치가 필요하다.
- Android 에뮬레이터 실행과 Android 빌드는 확인하지 않았다(AC6 은 둘 중 하나).

## 추가한 테스트
없음. 기존 테스트가 AC2, AC4, AC5, AC6 을 다룬다.
