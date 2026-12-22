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

## 문서

- [개발 지침](CLAUDE.md)
- [아키텍처와 로드맵](docs/architecture.md)
- [동기화 엔진 결정](docs/decisions/001-sync-engine.md)
