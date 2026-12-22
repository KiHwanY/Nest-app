# Stage 0 — 기반

> 상태: **승인됨** — architect 검토 2026-12-21, 사용자 승인 2026-12-22 (권장안대로 진행).

## 목표

빈 Flutter 프로젝트를 규칙(엄격 린트, feature-first, Riverpod 코드 생성, go_router)에 맞게 세팅하고 CI 로 analyze/test 를 자동화하며 동기화 엔진을 선정한다.

## 범위

- Flutter 프로젝트 생성(iOS, Android만), 패키지 설치, 엄격 린트
- feature-first 폴더 구조, go_router + Riverpod(코드 생성) 기본 앱(홈 화면 1개)
- build_runner(riverpod_generator, freezed, json_serializable) 동작 확인용 최소 코드
- UUID v7 ID 생성기(`lib/core/ids`): 1단계부터 쓰는 공통 규약의 기반
- 테스트 3종 골격: 단위 1, 위젯 1, integration_test 스모크 1
- GitHub Actions CI: `flutter analyze` + `flutter test` (push / pull_request)
- 동기화 엔진 비교·추천 문서 — [docs/decisions/001-sync-engine.md](../decisions/001-sync-engine.md) (architect 작성 완료)

## 범위 밖

- 실제 기능(장보기 목록, 가계부), 로컬 DB 스키마, **drift 및 동기화 엔진 패키지 설치** (아래 "drift 결정" 참고)
- 인증, 백엔드(Supabase/PowerSync 등) 계정·프로젝트 생성
- 웹·데스크톱 플랫폼, 다크모드·테마 시스템(6단계), 다국어
- CI 에서 iOS/Android 빌드·서명·배포 (6단계)

## 설계

### 폴더 구조

```
.github/workflows/ci.yml          # analyze + test
analysis_options.yaml
pubspec.yaml / pubspec.lock       # lock 파일 커밋
lib/
  main.dart                       # ProviderScope + runApp
  app.dart                        # NestApp (MaterialApp.router)
  core/
    router/
      app_router.dart             # @riverpod GoRouter
      app_router.g.dart           # 생성
      app_routes.dart             # 경로 상수
    ids/
      id_generator.dart           # IdGenerator 인터페이스 + UUID v7 구현 + provider
      id_generator.g.dart         # 생성
    app_info.dart                 # freezed + json_serializable 동작 확인용 값 객체
    app_info.freezed.dart / app_info.g.dart   # 생성
  features/
    home/
      presentation/
        home_screen.dart
  sync/
    .gitkeep                      # 3단계 전까지 비움
test/
  core/ids/id_generator_test.dart
  core/app_info_test.dart
  features/home/presentation/home_screen_test.dart
integration_test/
  app_smoke_test.dart
```

`data/`, `domain/` 하위 폴더는 실제 파일이 생길 때 만든다(빈 폴더 금지, `sync/` 만 예외).

### 핵심 클래스·인터페이스 시그니처

Riverpod 3.x / riverpod_generator 4.x 기준이다. 생성자는 Dart 3.14 의 `new` 문법을 쓴다(린트 `unnecessary_type_name_in_constructor`).

```dart
// lib/main.dart
void main();  // runApp(const ProviderScope(child: NestApp()))

// lib/app.dart
class NestApp extends ConsumerWidget {
  const new({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref); // MaterialApp.router(routerConfig: ref.watch(appRouterProvider), title: 'Nest')
}

// lib/core/router/app_routes.dart
abstract final class AppRoutes {
  static const String home = '/';
}

// lib/core/router/app_router.dart
@Riverpod(keepAlive: true)
GoRouter appRouter(Ref ref); // routes: [GoRoute(path: AppRoutes.home, builder: ... HomeScreen())], ref.onDispose(router.dispose)

// lib/core/ids/id_generator.dart
abstract interface class IdGenerator {
  /// UUID v7 문자열(소문자, 하이픈 포함 36자). 같은 인스턴스 안에서 단조 증가(시계가 10초 넘게 뒤로 가면 순서가 다시 시작됨).
  String newId();
}

final class UuidV7IdGenerator implements IdGenerator {
  @override
  String newId(); // package:uuid/v7monotonic.dart 의 UuidV7Monotonic
}

@Riverpod(keepAlive: true)
IdGenerator idGenerator(Ref ref); // 테스트에서 override 가능

// lib/core/app_info.dart
@freezed
abstract class AppInfo with _$AppInfo {
  const factory({required String name, required String version}) = _AppInfo;
  factory fromJson(Map<String, Object?> json) => _$AppInfoFromJson(json);
}

// lib/features/home/presentation/home_screen.dart
class HomeScreen extends StatelessWidget {
  const new({super.key});
  @override
  Widget build(BuildContext context); // Scaffold + AppBar(title: 'Nest') + 본문 Key('home.title')
}
```

`AppInfo` 는 코드 생성 3종을 검증하는 최소 값 객체다. 1단계에서 실제 엔티티가 생기면 지울지 유지할지 정한다.

### 데이터 흐름

데이터 계층 없음. 앱 시작 → `ProviderScope` → `appRouterProvider` → `HomeScreen` 렌더.

### 로컬 스키마·동기화 규칙 변경

없음. 단, 공통 레코드 규약의 `id`(UUID v7)를 만들 `IdGenerator` 를 이 단계에서 확정한다.

### 패키지와 버전 정책

pub.dev 에서 2026-12-21 에 확인한 최신 안정 버전이다. **정책:** `flutter pub add` 로 caret(`^`) 범위를 추가하고 `pubspec.lock` 은 커밋한다. 실제로 해석된 버전이 아래 표와 다르면(생성기 간 analyzer 충돌 등) 구현 보고에 해석 결과를 적는다. 메이저 버전 상향은 별도 커밋(`chore(deps): ...`)으로 하고 사용자에게 알린다.

| 구분 | 패키지 | 확인 버전 | 근거 |
| --- | --- | --- | --- |
| dependencies | flutter_riverpod | 3.5.0 | [pub.dev](https://pub.dev/packages/flutter_riverpod) |
| dependencies | riverpod_annotation | 4.0.8 | [pub.dev](https://pub.dev/packages/riverpod_annotation) |
| dependencies | go_router | 18.2.1 | [pub.dev](https://pub.dev/packages/go_router) |
| dependencies | freezed_annotation | 3.1.0 (설치 시 pub 이 해석) | — |
| dependencies | json_annotation | ^4.12.0 (json_serializable 6.15.2 의 요구 범위 >=4.12.0 <4.13.0) | [pub.dev](https://pub.dev/packages/json_serializable) |
| dependencies | material_ui | ^1.1.0 (1.14.0 으로 해석) — Flutter 3.50 템플릿이 추가하는 Material 패키지 | `flutter create` 출력 |
| dependencies | uuid | 4.7.0 — RFC 9562 v7 `uuid.v7()` 와 `UuidV7Monotonic` 지원 확인 | [pub.dev](https://pub.dev/packages/uuid) |
| dev_dependencies | riverpod_generator | 4.0.10 | [pub.dev](https://pub.dev/packages/riverpod_generator) |
| dev_dependencies | freezed | 4.0.3 | [pub.dev](https://pub.dev/packages/freezed) |
| dev_dependencies | json_serializable | 6.15.2 | [pub.dev](https://pub.dev/packages/json_serializable) |
| dev_dependencies | build_runner | 2.17.2 (2.15.2 부터 **Dart 3.11 이상** 필요) | [pub.dev](https://pub.dev/packages/build_runner), [changelog](https://pub.dev/packages/build_runner/changelog) |
| dev_dependencies | very_good_analysis | 11.1.0 (권장) | [pub.dev](https://pub.dev/packages/very_good_analysis) |
| dev_dependencies | flutter_test, integration_test | SDK 포함 | — |

- 린트: **very_good_analysis 권장.** flutter_lints 6.0.0 은 약 19개월 전 발행이고 규칙도 느슨하다([pub.dev](https://pub.dev/packages/flutter_lints)). `analysis_options.yaml` 은 `include: package:very_good_analysis/analysis_options.yaml` 로 시작한다. 생성 파일(`**/*.g.dart`, `**/*.freezed.dart`)은 analyzer `exclude` 에 넣는다. 규칙을 끄는 경우는 사유 주석과 함께 최소한으로 한다(예: 앱 프로젝트라 `public_member_api_docs` 비활성).
- Flutter SDK: docs.flutter.dev 릴리스 노트의 최신 stable 은 3.50.0 이다(2026-11-23 갱신본 기준, 발행일 미표기 — [release notes](https://docs.flutter.dev/release/release-notes)). T1 에서 `flutter --version` 출력(Flutter/Dart 버전)을 기록하고, Dart 가 3.11 이상인지 확인한다. `pubspec.yaml` 의 `environment.sdk` 하한은 설치된 Dart 버전으로 둔다.
- **build_runner `-d` 플래그:** 2.7.0 부터 무시되므로 쓰지 않는다([changelog](https://pub.dev/packages/build_runner/changelog)).

### drift 결정

**drift 설치는 1단계로 미룬다.** 엔진이 PowerSync 로 확정돼 로컬 DB 는 `powersync` + `drift` + `drift_sqlite_async` 조합으로 구성한다(ADR 001 §6). DB 연결 계층을 한 번에 짜기 위해 1단계 스파이크 후 함께 설치한다. 참고로 확인한 버전은 drift 2.36.0([pub.dev](https://pub.dev/packages/drift)), drift_sqlite_async 0.3.1(drift >=2.28.0 <3.0.0 요구)이다.

### CI (GitHub Actions)

로드맵 0단계에 "CI용 analyze/test" 가 있으므로 **범위에 넣는다.** 원격은 `KiHwanY/Nest-app` 이고 `main` push 와 모든 PR 에서 실행한다.

- `.github/workflows/ci.yml`: `ubuntu-latest`, `actions/checkout@v6`, `subosito/flutter-action@v2`(`flutter-version: 3.50.1` 고정, `cache: true`) → `flutter pub get --enforce-lockfile` → `dart run build_runner build` → `git add --intent-to-add .` 후 `git diff --exit-code`(생성 파일이 커밋본과 같은지, 새로 생긴 파일도 검출) → `dart format` 검사 → `flutter analyze` → `flutter test`. ([flutter-action](https://github.com/subosito/flutter-action))
- integration_test 와 iOS/Android 빌드는 CI 에 넣지 않는다(시뮬레이터 비용). 로컬 QA 에서 검증한다.
- 비밀값이 필요 없는 단계이므로 Secrets 설정은 없다.

## 작업 분할

| ID | 작업 | 산출물 | 예상 |
| --- | --- | --- | --- |
| T1 | `flutter create --platforms=ios,android --org <Q4> --project-name nest .` (기존 CLAUDE.md·docs 보존 확인), `flutter --version` 기록 | Flutter 기본 프로젝트, 버전 기록(구현 보고) | 1h |
| T2 | 패키지 설치(위 표), `analysis_options.yaml`(very_good_analysis + 생성 파일 exclude), `.gitignore` 에 `.env`, `*.env`, `dart_defines*.json`(비밀값 파일) 추가, 기본 counter 코드·테스트 제거 | `pubspec.yaml`, `pubspec.lock`, `analysis_options.yaml`, `.gitignore` | 1.5h |
| T3 | `main.dart`, `app.dart`, `core/router/*`, `features/home/presentation/home_screen.dart`, `sync/.gitkeep` 작성 → `dart run build_runner build`(라우터 생성 파일이 있어야 컴파일됨) | 홈 화면이 뜨는 기본 앱 | 2h |
| T4 | `core/ids/id_generator.dart`, `core/app_info.dart` 작성 → `dart run build_runner build` | `*.g.dart` 2개 이상, `*.freezed.dart` 1개 | 1.5h |
| T5 | 테스트: ID 생성기 단위 테스트, AppInfo JSON 왕복 테스트, 홈 화면 위젯 테스트, integration_test 스모크 | `test/**`, `integration_test/app_smoke_test.dart` | 2h |
| T6 | GitHub Actions CI 워크플로 | `.github/workflows/ci.yml` | 1h |
| T7 | iOS 시뮬레이터 또는 Android 에뮬레이터 실행 확인 + 스모크 테스트 실행 | 실행 확인 기록(QA 보고서) | 1h |
| T8 | 동기화 엔진 비교 문서 (architect) | `docs/decisions/001-sync-engine.md` | 완료 |

## 완료 기준 (AC)

| ID | 기준 | 검증 방법(명령·입력) | 기대 결과(수치) |
| --- | --- | --- | --- |
| AC1 | 정적 분석 무결 | `flutter analyze` | exit 0, 출력 `No issues found!` (error·warning·info **0건**) |
| AC2 | 단위·위젯 테스트 통과 | `flutter test` | exit 0, 테스트 **3개 이상**(ID 생성기·AppInfo·홈 위젯) 통과, 실패 0 |
| AC3 | 코드 생성 동작·재현성 | `dart run build_runner build` 후 `git status --porcelain` | exit 0. `app_router.g.dart`, `id_generator.g.dart`, `app_info.g.dart`, `app_info.freezed.dart` **4개 존재**. 커밋 후 재실행했을 때 변경 파일 **0개** |
| AC4 | UUID v7 생성 | 단위 테스트: `newId()` 1,000회 호출 | 1,000개 모두 고유. 정규식 `^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$` 일치 1,000/1,000. 생성 순서대로 문자열 정렬 순서 일치 |
| AC5 | 홈 화면 위젯 | 위젯 테스트: `ProviderScope(child: NestApp())` pump | `find.byKey(Key('home.title'))` 1개, AppBar 텍스트 `Nest` 1개, 예외 0 |
| AC6 | 실제 기기 실행 | `flutter test integration_test/app_smoke_test.dart -d <iOS 시뮬레이터 또는 Android 에뮬레이터 ID>` | exit 0, 스모크 테스트 1개 통과(홈 타이틀 표시). QA 보고서에 기기명·OS 버전 기록 |
| AC7 | 폴더 구조 | `ls lib/core/router lib/core/ids lib/features/home/presentation lib/sync` | 4개 경로 모두 존재. `lib/` 루트 Dart 파일은 `main.dart`, `app.dart` **2개만** |
| AC8 | 위젯 파일 크기 | `wc -l lib/**/*.dart` (생성 파일 제외) | 모든 파일 **250줄 이하** |
| AC9 | 비밀값 미포함 | `git grep -nIiE "(api[_-]?key|secret|password|token)\s*[:=]\s*['\"][^'\"]+" -- . ':!docs'`, `.gitignore` 확인 | 매치 **0건**. `.gitignore` 에 `.env` 패턴 포함 |
| AC10 | 의존성 고정 | `git ls-files pubspec.lock`, `pubspec.yaml` 확인 | lock 파일 추적됨. 패키지 표의 12개(SDK 제외) 모두 선언됨. drift·동기화 엔진 패키지 **0개** |
| AC11 | CI | 원격 있음: push 후 GitHub Actions 실행 / 원격 없음: `ci.yml` 의 단계를 로컬에서 같은 순서로 실행 | 원격: 워크플로 결과 success 1회 / 로컬: 각 단계 exit 0 |
| AC12 | 동기화 엔진 ADR | `docs/decisions/001-sync-engine.md` 검토 | 후보 **3개 이상**, 비교표 8개 열(비용·Flutter SDK·오프라인 쓰기·충돌·셀프호스팅·백엔드·그룹 권한·drift), 1·2순위 추천, 근거 링크·확인일 포함 |

## 리스크·안전

| 리스크 | 영향 | 대응 |
| --- | --- | --- |
| 코드 생성기 간 의존성 충돌(riverpod_generator·freezed·json_serializable 이 analyzer/build 버전을 공유) | `pub get` 실패 | 생성기 3개를 한 번에 `flutter pub add` 하고, 충돌 시 pub 이 고른 최신 호환 조합을 쓴 뒤 해석 결과를 보고한다. 임의로 `dependency_overrides` 를 쓰지 않는다 |
| 설치된 Flutter 의 Dart < 3.11 | build_runner 2.17 설치 불가 | T1 에서 버전 확인. 낮으면 `flutter upgrade` 여부를 사용자에게 묻는다 |
| `flutter create .` 이 기존 파일과 겹침 | CLAUDE.md, docs 손상 | 실행 전 `git status` 로 기존 파일이 추적되는지 확인(필요하면 먼저 docs 커밋). 실행 후 `git diff -- CLAUDE.md docs` 변경 0 확인 |
| very_good_analysis 규칙이 생성 코드·테스트에서 대량 경고 | AC1 실패 | 생성 파일 exclude. 규칙 비활성화는 사유 주석과 함께 최소화하고 reviewer 가 확인 |
| 번들 ID(`--org`)를 나중에 바꾸기 어려움 | 스토어 등록 시 재작업 | 임시 값 `dev.nest` 로 생성(Q4). 스토어 등록 전인 6단계 전에 확정한다 |
| iOS 실행 환경(Xcode·CocoaPods/SwiftPM) 미비 | AC6 지연 | Android 에뮬레이터로 대체 가능(AC6 는 둘 중 하나) |
| 비밀값 유출 | 보안 사고 | 0단계는 비밀값이 필요 없다. 백엔드 계정·키 생성은 2단계에서 사용자가 직접 하고, `.gitignore` 패턴은 T2 에서 미리 둔다 |

## 결정 사항 (열린 질문의 답)

2026-12-22 사용자가 권장안을 승인했다. Q1·Q4 는 직접 확정했고, 나머지는 권장안을 기본값으로 진행한다. 결과로 확인된 값은 다음과 같다.

- Q3: Flutter 3.50.1 기본값은 **iOS 15.0, Android API 24** 이다.
- Q4: `--org dev.nest` → 앱 ID 는 **`dev.nest.nest`** (임시, 6단계 전에 확정).
- Q5: 원격 저장소 `KiHwanY/Nest-app` (public).

| # | 질문 | 채택한 권장안 |
| --- | --- | --- |
| Q1 | 동기화 엔진 최종 선택 | **PowerSync + Supabase** (2순위 Firestore). 근거는 ADR 001 §5 |
| Q2 | 인증 방식 | 2단계 기준 **이메일 매직링크/OTP + Apple·Google 소셜**. iOS 에 소셜 로그인을 넣으면 Sign in with Apple 이 사실상 필요하다(스토어 정책은 2단계에서 공식 문서로 재확인). 엔진이 Supabase 면 Supabase Auth 사용 |
| Q3 | 최소 지원 OS 버전 | Flutter 최신 stable 의 기본 최소값을 따른다(정확한 값은 T1 생성 프로젝트에서 확인해 보고, 공식 문서로 미확인). PowerSync SDK 최소 요구치는 1단계 스파이크에서 확인 |
| Q4 | 번들 ID / `--org` 값 | 사용자가 보유한 도메인 역순(예: `com.<도메인>`). 없으면 임시 `dev.nest` 로 두고 6단계 전에 확정 |
| Q5 | GitHub 원격 저장소가 있는가 (CI 실행 여부) | CI 워크플로 파일은 0단계에 넣는다. 원격이 없으면 AC11 을 로컬 실행으로 판정 |
| Q6 | 린트 패키지 | **very_good_analysis** |
| Q7 | 무료 티어의 1주 비활성 정지(PowerSync Cloud, Supabase) 수용 여부 | 개발 기간에는 수용하고 필요할 때 재활성화. 출시 전 유료 전환 또는 셀프호스팅을 6단계에서 결정 |
