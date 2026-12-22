# Nest

오프라인에서도 동작하는 가족·룸메이트용 공유 가계부 & 장보기 앱입니다. (Flutter, local-first)

## 시작하기

Flutter 3.50.1(stable) 이상이 필요합니다.

```bash
flutter pub get
dart run build_runner build
flutter run
```

장보기는 서버 없이 동작합니다. 로그인까지 쓰려면 Docker 와 [Supabase CLI](https://supabase.com/docs/guides/local-development/cli/getting-started) 3.7.0 이 필요합니다.

```bash
tool/start_backend.sh
flutter run --dart-define-from-file=dart_defines.local.json
```

로그인 코드 메일은 실제로 발송되지 않고 http://127.0.0.1:54324 에서 볼 수 있습니다. 끌 때는 `supabase stop` 을 실행합니다.

직접 만든 설정 파일에는 `SUPABASE_URL` 과 `SUPABASE_PUBLISHABLE_KEY` 두 값만 넣습니다. secret key 는 앱에 넣지 않습니다. `dart_defines*.json` 은 커밋되지 않습니다.

## 검사

```bash
flutter analyze
flutter test
```

서버 규칙은 로컬 Supabase 를 켠 뒤 검사합니다.

```bash
supabase test db
flutter test test_backend --dart-define-from-file=dart_defines.local.json
```

## 진행 상황

| 단계 | 내용 | 상태 |
| --- | --- | --- |
| 0 | Flutter 기반·폴더 구조·린트·CI | 완료 (병합됨) |
| 1 | 로컬 전용 장보기 목록 (CRUD·체크·정렬·스와이프 삭제) | 완료 (병합됨) |
| 2a | 이메일 코드 로그인, 이름·로그아웃·계정 삭제, 서버 권한 규칙(그룹·구성원·초대 RPC) | 완료 |
| 2b | 그룹 생성·초대·구성원 관리 화면 | 다음 |

2a 에서 동작하는 것:

- 이메일로 받은 6자리 코드로 로그인하고, 앱을 다시 켜도 세션이 유지됩니다(iOS Keychain 등 보안 저장소 사용).
- 이름 변경, 로그아웃, 계정 삭제가 됩니다. 로그인하지 않아도 장보기 목록은 그대로 쓸 수 있습니다.
- 그룹·구성원·초대는 서버 측 권한 규칙(모든 쓰기를 RPC 로만 허용, RLS)으로 보호합니다. 그룹 화면은 2b 에서 만듭니다.

아직 확인하지 못한 것: 실제 메일 발송(개발용 Supabase 프로젝트와 도메인 필요), Android(SDK 필요). 둘 다 2b 에서 확인합니다.

## 문서

- [개발 지침](CLAUDE.md)
- [아키텍처와 로드맵](docs/architecture.md)
- [동기화 엔진 결정](docs/decisions/001-sync-engine.md)
- [2단계 설계(인증·그룹)](docs/stages/stage-2.md)
- [2단계 QA 보고서](docs/qa/stage-2-report.md)
