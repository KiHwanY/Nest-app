# Nest

오프라인에서도 동작하는 가족·룸메이트용 공유 가계부 & 장보기 앱입니다. (Flutter, local-first)

## 시작하기

Flutter 3.50.1(stable) 이상이 필요합니다.

```bash
flutter pub get
dart run build_runner build
flutter run
```

장보기는 서버 없이 동작합니다. 로그인과 동기화까지 쓰려면 Docker 와 [Supabase CLI](https://supabase.com/docs/guides/local-development/cli/getting-started) 3.7.0 이 필요합니다.

```bash
tool/start_backend.sh
flutter run --dart-define-from-file=dart_defines.local.json
```

로그인 코드 메일은 실제로 발송되지 않고 http://127.0.0.1:54324 에서 볼 수 있습니다. 끌 때는 `tool/stop_backend.sh`, DB 를 비우고 처음부터 다시 만들 때는 `tool/reset_backend.sh` 를 실행합니다.

직접 만든 설정 파일에는 `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, `POWERSYNC_URL` 세 값만 넣습니다. 하나라도 없으면 로그인 없이 동작합니다. secret key 는 앱에 넣지 않습니다. `dart_defines*.json` 은 커밋되지 않습니다.

## 검사

```bash
flutter analyze
flutter test
```

서버 규칙과 두 기기 동기화는 `tool/start_backend.sh` 로 서버를 켠 뒤 검사합니다.

```bash
supabase test db
flutter test test_backend --dart-define-from-file=dart_defines.local.json
```

시뮬레이터 E2E 는 앱을 지웠다 설치하므로 전용 시뮬레이터에서 파일별로 실행합니다.

```bash
flutter test integration_test/sync_flow_test.dart -d <기기 ID> --dart-define-from-file=dart_defines.local.json
```

## 진행 상황

| 단계 | 내용 | 상태 |
| --- | --- | --- |
| 0 | Flutter 기반·폴더 구조·린트·CI | 완료 (병합됨) |
| 1 | 로컬 전용 장보기 목록 (CRUD·체크·정렬·스와이프 삭제) | 완료 (병합됨) |
| 2a | 이메일 코드 로그인, 이름·로그아웃·계정 삭제, 서버 권한 규칙(그룹·구성원·초대 RPC) | 완료 (병합됨) |
| 2b | 그룹 생성·초대·구성원 관리 화면 | 완료 (병합됨) |
| 3a | 동기화 서버·엔진, 충돌 규칙, 두 기기 자동 시험 (화면 변화 없음) | 완료 (병합됨) |
| 3b | 그룹 장보기 화면, 동기화 상태 표시, 로그아웃 처리 | 완료 (병합됨) |
| 3c | 담당자, 이 휴대폰 목록 가져오기, 개발 서버 확인 | 진행 중 |
| 디자인 | [동네 시장과 우리집](docs/stages/design-market.md): 테마, 그림, 움직임 | 진행 중 |

지금 동작하는 것:

- 이메일로 받은 6자리 코드로 로그인하고, 앱을 다시 켜도 세션이 유지됩니다(iOS Keychain 등 보안 저장소 사용).
- 이름 변경, 로그아웃, 계정 삭제가 됩니다. 로그인하지 않아도 장보기 목록은 그대로 쓸 수 있습니다.
- 그룹·구성원·초대는 서버 측 권한 규칙(모든 쓰기를 RPC 로만 허용, RLS)으로 보호합니다.
- 그룹을 만들고 8자리 초대 코드로 다른 사람을 부릅니다. 소유자는 이름 변경, 코드 재발급·취소, 내보내기, 소유권 넘기기, 그룹 삭제를 할 수 있습니다.
- 그룹 정보는 오프라인에서도 마지막으로 받은 내용을 볼 수 있습니다. 그룹을 바꾸는 일은 인터넷이 필요합니다.
- 그룹 장보기 목록을 구성원끼리 자동으로 공유합니다. 오프라인에서 쓴 내용은 다시 연결되면 올라가고, 상태는 목록 위에 한 줄로 보입니다.
- 화면 제목을 눌러 그룹 목록과 "이 휴대폰" 목록을 오갑니다. "이 휴대폰" 목록은 공유되지 않으며, 로그아웃해도 남습니다.
- "이 휴대폰" 목록의 물건을 그룹 목록에 복사할 수 있습니다. 원본은 남고, 여러 번 해도 겹치지 않습니다.
- 그룹 장보기의 물건마다 담당자를 정할 수 있습니다. 그 사람이 그룹에서 나가면 비워집니다.
- 보내지 못한 변경이 있으면 로그아웃하기 전에 먼저 보내고, 남으면 버릴지 묻습니다.

아직 확인하지 못한 것: 실제 메일 발송(개발용 Supabase 프로젝트와 도메인 필요), Android(SDK 필요). 둘 다 준비되면 별도 PR 로 확인합니다.

## 문서

- [개발 지침](CLAUDE.md)
- [아키텍처와 로드맵](docs/architecture.md)
- [동기화 엔진 결정](docs/decisions/001-sync-engine.md)
- [3단계 설계(동기화)](docs/stages/stage-3.md)
- [2단계 설계(인증·그룹)](docs/stages/stage-2.md)
- [2단계 QA 보고서](docs/qa/stage-2-report.md)
