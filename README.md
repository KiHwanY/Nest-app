<div align="center">

# 🏠 Nest

**가족·룸메이트가 함께 쓰는 장보기 목록과 가계부**

인터넷이 없어도 동작 · 연결되면 자동 동기화

<sub>장보기 사용 가능 · 가계부 개발 중</sub>

[![CI](https://github.com/KiHwanY/Nest-app/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/KiHwanY/Nest-app/actions/workflows/ci.yml)
![Flutter](https://img.shields.io/badge/Flutter-3.50.1-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.14-0175C2?logo=dart&logoColor=white)

[화면](#-화면) · [기능](#-기능) · [진행 상황](#-진행-상황) · [시작하기](#-시작하기) · [구조](#-구조) · [검사](#-검사) · [문서](#-문서)

</div>

## 📱 화면

| 장보기 | 다 담았을 때 | 그룹 | 로그인 |
| :---: | :---: | :---: | :---: |
| <img src="docs/images/shopping.png" width="175" alt="과일 가게 모양의 그룹 장보기 목록"> | <img src="docs/images/done.png" width="175" alt="모두 담은 뒤 나오는 축하 카드"> | <img src="docs/images/group.png" width="175" alt="구성원 얼굴이 창문에 보이는 집과 초대 코드"> | <img src="docs/images/sign-in.png" width="175" alt="둥지 그림이 있는 이메일 로그인 화면"> |

## ✨ 기능

**장보기**
- 물건 추가·수정·체크·삭제, 삭제 실행 취소
- 물건별 담당자 지정, 담당자가 그룹을 나가면 자동 해제
- 로그인 없이 쓰는 개인용 "이 휴대폰" 목록, 로그아웃 후에도 유지
- "이 휴대폰" 목록을 그룹으로 복사: 원본 유지, 중복 없음

**그룹**
- 그룹 생성, 8자리 초대 코드로 참여
- 소유자 권한: 이름 변경, 코드 재발급·취소, 내보내기, 소유권 이전, 그룹 삭제
- 오프라인에서는 마지막으로 받은 정보 조회만 가능, 변경은 인터넷 필요

**동기화**
- 오프라인에서 쓴 내용은 재연결 시 자동 전송
- 동기화 상태를 목록 위에 한 줄로 표시
- 보내지 못한 변경은 로그아웃 전에 먼저 전송, 남으면 폐기 여부 확인

**계정·보안**
- 비밀번호 없는 6자리 이메일 코드 로그인
- 이름 변경, 로그아웃, 계정 삭제
- 그룹 데이터는 구성원만 접근: 서버 측 권한 규칙(RLS·RPC)으로 차단
- 로그인 정보는 기기 보안 저장소(iOS Keychain 등)에 보관

## 🚦 진행 상황

| 단계 | 내용 | 상태 |
| :---: | --- | :---: |
| 0 | 프로젝트 기반, 린트, CI | ✅ 완료 |
| 1 | 로컬 장보기 목록 | ✅ 완료 |
| 2 | 로그인, 그룹, 초대, 서버 권한 규칙 | ✅ 완료 |
| 3a·3b | 동기화 엔진, 그룹 장보기 공유 | ✅ 완료 |
| 3c | 담당자, 목록 가져오기, 새 디자인 | 🔄 개발 서버 확인 남음 |
| 4 | 공유 가계부, 정산 | 🔨 서버·계산·저장(4a) 구현, 화면(4b·4c) 예정 |
| 5 | 월별 통계, 예산·푸시 알림 | ⏳ 예정 |
| 6 | 다크모드, 앱 아이콘, 스토어 배포 준비 | ⏳ 예정 |

**미확인 항목**
- 실제 메일 발송: 도메인과 개발용 Supabase 프로젝트 필요
- Android 실행: Android SDK 필요
- 실제 기기와 화면 읽기 기능(VoiceOver)

## 🚀 시작하기

**준비물**

| 용도 | 필요한 것 |
| --- | --- |
| 앱 실행 | Flutter 3.50.1 이상 (stable) |
| 로그인·동기화 | Docker, [Supabase CLI](https://supabase.com/docs/guides/local-development/cli/getting-started) 3.7.0 |

**1. 앱만 실행** — 서버 없이 장보기 사용

```bash
flutter pub get
flutter run
```

**2. 로컬 서버와 함께 실행** — 로그인·그룹·동기화 포함

```bash
tool/start_backend.sh
flutter run --dart-define-from-file=dart_defines.local.json
```

- 로그인 코드 확인: http://127.0.0.1:54324 (메일은 실제로 발송되지 않음)

**서버 명령**

| 명령 | 동작 |
| --- | --- |
| `tool/start_backend.sh` | 서버 시작, `dart_defines.local.json` 생성 |
| `tool/stop_backend.sh` | 서버 종료 |
| `tool/reset_backend.sh` | ⚠️ DB를 비우고 처음부터 다시 생성 |

<details>
<summary><b>설정 파일을 직접 만들 때</b></summary>

- 필요한 값: `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, `POWERSYNC_URL`
- 하나라도 없으면 로그인 없이 동작
- 앱에 secret key 입력 금지
- `dart_defines*.json`은 git에서 제외

</details>

## 🧱 구조

**기술 스택**

| 영역 | 사용 기술 |
| --- | --- |
| 앱 | Flutter, Dart |
| 상태관리·라우팅 | Riverpod, go_router |
| 로컬 DB | SQLite (Drift, PowerSync) |
| 서버 | Supabase (PostgreSQL, Auth) |
| 동기화 | PowerSync |

**폴더**

```text
lib/
├── core/       공통: 테마, 라우터, DB, 공용 위젯
├── sync/       동기화 계층
└── features/   기능별 화면·규칙·저장소
    ├── auth/       로그인, 계정
    ├── groups/     그룹, 초대
    └── shopping/   장보기
supabase/       DB 구조, 권한 규칙, 메일 템플릿
powersync/      동기화 서버 설정
tool/           서버 실행·점검 도구
```

**핵심 원칙**
- 화면은 항상 로컬 DB만 읽기
- 장보기 변경은 로컬에 먼저 저장, 그 뒤 서버로 전송
- 권한 판단은 서버가 담당

## ✅ 검사

| 대상 | 명령 | 서버 |
| --- | --- | :---: |
| 코드 규칙 | `flutter analyze` | - |
| 단위·화면 | `flutter test` | - |
| 서버 권한 규칙 | `supabase test db` | 필요 |
| 두 기기 동기화 | `flutter test test_backend --dart-define-from-file=dart_defines.local.json` | 필요 |

<details>
<summary><b>시뮬레이터 E2E</b></summary>

- 앱을 지웠다 다시 설치하므로 전용 시뮬레이터 사용
- 한 번에 파일 하나씩 실행

```bash
flutter test integration_test/sync_flow_test.dart -d <기기 ID> --dart-define-from-file=dart_defines.local.json
```

</details>

<details>
<summary><b>모델·Provider·DB 테이블을 고쳤을 때</b></summary>

- 생성 파일을 다시 만들고 함께 커밋

```bash
dart run build_runner build
```

</details>

## 📚 문서

| 구분 | 문서 |
| --- | --- |
| 개요 | [아키텍처와 로드맵](docs/architecture.md) · [개발 지침](CLAUDE.md) · [동기화 엔진 결정](docs/decisions/001-sync-engine.md) |
| 설계 | [0단계](docs/stages/stage-0.md) · [1단계](docs/stages/stage-1.md) · [2단계](docs/stages/stage-2.md) · [3단계](docs/stages/stage-3.md) · [4단계](docs/stages/stage-4.md) · [디자인](docs/stages/design-market.md) |
| QA 보고서 | [0단계](docs/qa/stage-0-report.md) · [1단계](docs/qa/stage-1-report.md) · [2단계](docs/qa/stage-2-report.md) · [3단계](docs/qa/stage-3-report.md) · [디자인](docs/qa/design-market-report.md) |
