# Nest — 프로젝트 지침

## 프로젝트 개요

- 앱 이름(가칭): **Nest** — 가족·룸메이트용 공유 가계부 + 장보기 목록
- 핵심 가치: 인터넷이 없어도 모든 기능이 동작하고, 연결되면 구성원 간 자동 동기화된다 (**local-first**).
- 플랫폼: iOS, Android (웹은 후순위)
- 주요 기능
  - 그룹(가족/룸메이트) 생성·초대
  - 공유 장보기 목록(체크, 담당자)
  - 공유 가계부(지출 입력, 카테고리, 정산)
  - 월별 통계
  - 오프라인 동작 + 자동 동기화 + 충돌 해결
  - 푸시 알림
- 전체 설계와 단계 로드맵: [docs/architecture.md](docs/architecture.md)
- 단계별 설계 문서: `docs/stages/stage-N.md` / 기술 결정 기록: `docs/decisions/NNN-*.md` / QA 보고서: `docs/qa/stage-N-report.md`

## 기술 스택 (확정)

| 영역 | 선택 |
| --- | --- |
| 프레임워크 | Flutter (최신 stable) + Dart (null safety, strict lint) |
| 상태관리 | Riverpod (코드 생성 방식, `riverpod_annotation` + `riverpod_generator`) |
| UI 패키지 | `material_ui` (Flutter 3.50 부터 Material 이 별도 패키지. `package:flutter/material.dart` 대신 사용) |
| 로컬 DB | SQLite (1단계에서 `powersync` + `drift` + `drift_sqlite_async` 로 구성) |
| 라우팅 | go_router |
| 모델/직렬화 | freezed + json_serializable |
| 테스트 | flutter_test(단위·위젯), integration_test(E2E) |
| 린트 | very_good_analysis |
| 동기화 엔진 | **PowerSync + Supabase** — [ADR 001](docs/decisions/001-sync-engine.md) (2026-12-22 확정) |

동기화 엔진 선정 조건: 무료 티어 또는 셀프호스팅 가능 / Flutter SDK 공식 지원 / 오프라인 쓰기 지원 / 충돌 해결 방식 명확 / 가능하면 PostgreSQL 이외 백엔드도 검토.

## 폴더 구조 원칙 (feature-first)

```
lib/
  main.dart
  app.dart                  # MaterialApp.router, 테마
  core/                     # 공통: 라우터, 테마, 에러, 유틸, 공용 위젯, DB 초기화
  sync/                     # 동기화 계층: 엔진 어댑터, 큐, 연결 상태, 충돌 해결
  features/
    <feature>/
      data/                 # Repository 구현, DAO, DTO, 로컬 테이블
      domain/               # 엔티티(freezed), Repository 인터페이스, 도메인 규칙
      presentation/         # 화면, 위젯, Riverpod Notifier
test/                       # lib/ 구조를 미러링
integration_test/
docs/
```

- feature 간 직접 import 는 `domain` 계층만 허용한다. 다른 feature 의 `data`/`presentation` 을 import 하지 않는다.
- `core/` 는 feature 를 import 하지 않는다. 예외는 조립 파일 2개뿐이다: `core/router/app_router.dart`(화면), `core/db/app_database.dart`(테이블).
- 엔진 패키지(`powersync`, `sqlite_async`, `drift_sqlite_async`)는 `lib/sync` 에서만 import 한다.
- `sync/` 는 feature 를 모른다. feature 의 Repository 가 `sync/` 의 인터페이스를 사용한다.

## 작업 방식 (멀티 에이전트)

1. **architect** 서브에이전트가 `docs/stages/stage-N.md` 를 작성·보완한다. (코드 작성 금지)
2. **사용자 승인 후에만** 구현을 시작한다. 열린 질문이 남아 있으면 먼저 사용자에게 묻는다.
3. **메인 세션(개발자)** 이 구현하고 테스트를 작성한다.
4. **reviewer** 서브에이전트가 `git diff` 기준으로 검수한다. (코드 수정 금지) `[차단]` 항목은 수정 후 재검수한다.
5. **qa** 서브에이전트가 완료 기준(AC)을 실제 실행으로 검증한다.
6. 통과 시 **Conventional Commits** 로 커밋하고 사용자에게 요약 보고한다. **다음 단계로 넘어가기 전 사용자 확인 필수.**

커밋 예: `feat(shopping): add local CRUD for shopping items`, `chore: set up lints and folder structure`, `docs(stage-1): define acceptance criteria`.

## 코딩 규칙

- `dynamic` 남용 금지. JSON 경계에서도 즉시 타입 있는 모델로 변환한다.
- 비즈니스 로직은 위젯 밖(Notifier / Repository / domain)에 둔다. 위젯은 상태를 그리고 이벤트를 전달만 한다.
- 모든 DB 접근은 Repository 를 경유한다. 위젯·Notifier 에서 DB/DAO 를 직접 호출하지 않는다.
- 위젯 파일이 250줄을 넘으면 하위 위젯으로 분리한다.
- `StreamSubscription`, `TextEditingController`, `AnimationController` 등은 반드시 dispose 한다. Riverpod 에서는 `ref.onDispose` 를 사용한다.
- 코드 생성 파일(`*.g.dart`, `*.freezed.dart`)은 커밋한다(CI 재현성). 직접 수정하지 않는다.

## local-first 규칙

- **UI 는 항상 로컬 DB 만 읽는다.** 네트워크 응답을 화면에 직접 바인딩하지 않는다.
- **쓰기는 로컬에 먼저 기록한 뒤 동기화 큐로 보낸다.** 네트워크 실패가 사용자 쓰기 실패가 되어서는 안 된다.
- 모든 동기화 대상 레코드는 다음 필드를 가진다.
  - `id`: UUID v7 (클라이언트 생성)
  - `updatedAt`: UTC 타임스탬프
  - `deletedAt`: nullable, soft delete. 하드 삭제 금지(동기화 대상 테이블)
- 조회 쿼리는 기본적으로 `deletedAt IS NULL` 조건을 포함한다.

## 보안 규칙

- API 키·비밀값은 코드와 커밋에 넣지 않는다. `--dart-define` / `--dart-define-from-file` 또는 `.env` + `.gitignore` 를 사용한다.
- 그룹 데이터는 해당 그룹 구성원만 접근 가능하도록 **서버 측 권한 규칙**을 필수로 둔다. 클라이언트 필터링만으로 권한을 대신하지 않는다.
- 로그에 개인정보(이메일, 금액 상세 등)를 남기지 않는다.

## 자주 쓰는 명령

```bash
flutter pub get
dart run build_runner build
flutter test
flutter analyze
flutter run
```
