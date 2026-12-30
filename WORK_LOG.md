## 2026-12-21 18:58 ~ 19:07 (약 9분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `main` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 | 7 files changed, +682 / -0 |
| 커밋 | `-` |

### 요청
- Nest(오프라인 우선 공유 가계부·장보기 목록 Flutter 앱)의 프로젝트 지침, 서브에이전트(architect/reviewer/qa), 아키텍처 문서, 0단계 문서 초안 생성.
- architect 로 stage-0 보완과 동기화 엔진 비교 문서 작성. 구현은 사용자 승인 전까지 보류.

### 처리 결과
- `CLAUDE.md` 에 기술 스택, feature-first 폴더 원칙, 멀티 에이전트 작업 절차, 코딩·local-first·보안 규칙을 정리했다.
- `.claude/agents/` 에 architect(docs/ 전용), reviewer(수정 금지, 검사용 Bash), qa(sonnet, test/·docs/qa/ 만 작성) 를 frontmatter 와 함께 정의했다.
- `docs/architecture.md` 에 계층 구조·데이터 흐름·0~6단계 로드맵·공통 레코드 규약을 작성했다.
- 신규 에이전트가 현재 세션에 로드되지 않아(`architect` not found), architect.md 지침을 주입한 general-purpose 에이전트로 `docs/stages/stage-0.md` 를 보완(작업 T1~T8, AC1~AC12, 패키지 버전표, CI 포함)하고 `docs/decisions/001-sync-engine.md` 를 작성했다. 추천은 PowerSync + Supabase, 2순위 Firestore.
- 특이사항: 이 Mac 에 flutter/dart 미설치. build_runner 2.7.0+ 에서 `-d` 플래그가 무시된다는 architect 지적은 CLAUDE.md 에 아직 반영하지 않았다.
- 미완료: 열린 질문 답변·사용자 승인 대기, 구현(T1~T8)·reviewer·qa·커밋 미진행.

---
## 2026-12-22 10:20 ~ 10:22 (약 2분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `main` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 | 1 files changed, +530 / -0 |
| 커밋 | `-` |

### 요청
- plan-doc 으로 0단계 계획서를 만들고, 승인 전에 해결해야 할 항목만 나열.

### 처리 결과
- 저장소 밖 바탕화면의 `계획서/NEST_0단계기반_계획서.html` 에 0단계 구현 계획서를 작성했다. 변경 규모는 이 파일의 라인 수다. plan-doc 의 파일명 규칙은 PCFILTER 용이라 접두어를 NEST 로 바꿨다.
- 개발 환경을 조회해 Flutter 외에 Xcode 와 Android Studio 도 없음을 확인하고 승인 전 해결 항목에 넣었다.
- stage-0 설계에서 고칠 점 3가지(T3 의 코드 생성 순서, CI 의 미추적 생성 파일 검사, 문서 보존 검사용 선행 커밋)를 찾아 계획서에 적었다. 설계 문서에는 아직 반영하지 않았다.
- 미완료: Flutter·Xcode 설치, 번들 ID·동기화 엔진 결정, 문서 선행 커밋, 0단계 구현 승인 대기.

---
## 2026-12-22 10:30 ~ 10:30 (약 1분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `main` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 | 0 files changed, +0 / -0 |
| 커밋 | `-` |

### 요청
- 새로 만든 공개 GitHub 저장소를 로컬 저장소에 연결.

### 처리 결과
- `origin` 을 `https://github.com/KiHwanY/Nest-app.git` 로 등록하고 접근 권한과 빈 저장소 상태를 확인했다. git 설정만 바뀌어 파일 변경은 없다.
- 미완료: 커밋 작성자 이메일 결정, 첫 커밋과 push.

---
## 2026-12-22 10:32 ~ 10:32 (약 1분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `main` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 | 0 files changed, +0 / -0 |
| 커밋 | `ecdcb75` |

### 요청
- 커밋 작성자 이메일 교체.

### 처리 결과
- 이 저장소의 git 설정에만 새 이메일을 지정하고, push 전이던 커밋 2개의 작성자를 새 이메일로 다시 기록했다. 전역 git 설정과 커밋된 문서 내용은 그대로다.
- 미완료: 공개 저장소 push.

---
## 2026-12-22 10:34 ~ 10:42 (약 8분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `feature/stage-0-foundation (from main)` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 |  87 files changed, +3002 / -31 |
| 커밋 | `a7ffeb9` |

### 요청
- 권장안(번들 ID `dev.nest`, 동기화 엔진 PowerSync + Supabase)대로 0단계 구현 시작.

### 처리 결과
- Flutter 3.50.1 로 iOS·Android 프로젝트를 만들고 `lib/` 에 홈 화면, go_router 라우터, UUID v7 `IdGenerator` 를 추가했다. ID 는 생성 순서대로 정렬되도록 `UuidV7Monotonic` 을 썼다. (`flutter create`·코드 생성 파일 포함)
- `.github/workflows/ci.yml` 은 Flutter 버전을 고정하고, 생성 파일이 커밋본과 다르면 실패하게 했다.
- reviewer 검수 통과([차단] 0건). 권장 사항대로 keepAlive 누락을 잡도록 테스트를 보강하고, 공개 저장소에 서명 키가 올라가지 않게 `.gitignore` 패턴을 추가했다.
- qa 검증 결과 통과 11, 실패 0, 미검증 1. iPhone 17 시뮬레이터 스모크 테스트를 포함하며 상세는 `docs/qa/stage-0-report.md` 에 있다.
- 특이사항: `docs/decisions/001-sync-engine.md` 의 PowerSync 서버 라이선스가 FSL 로 잘못 적혀 있어 Apache-2.0(2026-11-03 전환)으로 정정했다.
- 미완료: AC11(GitHub Actions 실제 실행)은 PR 을 열어야 확인할 수 있다. Android 에뮬레이터 실행은 확인하지 않았다.

---
## 2026-12-22 11:11 ~ 11:20 (약 9분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `docs/stage-1-design (from main)` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 |  3 files changed, +377 / -6 |
| 커밋 | `-` |

### 요청
- 0단계 PR 병합과 1단계(로컬 전용 장보기 목록) 설계 시작.

### 처리 결과
- PR #1 을 `main` 에 병합했고(`72413c7`) 병합 후 CI 도 통과했다. `docs/qa/stage-0-report.md` 의 AC11 을 통과로 갱신했다.
- PowerSync 와 drift 조합을 저장소 밖 임시 프로젝트에서 시험했다. 연결 없는 CRUD·watch·재시작 유지와 로컬 → 동기화 테이블 복사가 동작했고, SQL 기본값·NOT NULL·UPSERT 는 쓸 수 없음을 확인했다.
- architect 가 `docs/stages/stage-1.md` 를 작성했다(작업 T1~T9, AC1~AC24). 3단계 업로드 거부를 피하려고 로컬 전용 테이블로 시작하는 안을 추천했다. `docs/decisions/001-sync-engine.md` 의 미확인 항목도 시험 결과로 갱신했다.
- 미완료: 1단계 열린 질문 답변과 승인 대기. 설계 문서는 아직 커밋하지 않았다.

---
## 2026-12-22 11:21 ~ 11:55 (약 34분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `feature/stage-1-shopping-list (from docs/stage-1-design)` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 | 48 files changed, 3638 insertions(+), 368 deletions(-) |
| 커밋 | `2993e5d` |

### 요청
- 1단계(로컬 전용 장보기 목록)를 권장안대로 구현하고, QA 가 끝나면 커밋과 PR 업데이트.

### 처리 결과
- `lib/features/shopping` 에 추가·수정·체크·삭제(실행 취소)·완료 비우기를 구현하고 홈 화면을 대체했다. DB 연결(`lib/sync`)은 앞선 커밋 `f60d36e` 에 있고, 변경 규모는 이번 커밋 기준이다. (자동 생성 파일 포함)
- 테스트 중 찾은 결함을 고쳤다: 삭제 저장 실패 시 화면 오류, DB 를 동시에 두 번 닫을 때의 오류.
- reviewer 통과([차단] 0건). 스크린 리더 사용 중 실행 취소 유지, 실행 취소 실패 시 재시도를 반영했다.
- qa 통과 22, 실패 0, 미검증 2. 발견된 D1(다른 쓰기가 실패하면 실행 취소가 사라짐)을 고치고 회귀 테스트를 추가했다. 상세는 `docs/qa/stage-1-report.md`.
- 최종 확인: analyze 0건, 단위·위젯 테스트 58개, iOS E2E 통과.
- 미완료: 전체 코드에 대한 CI 결과 확인, Android 실행 확인(SDK 미설치). D1 수정분은 reviewer·qa 재검증을 받지 않았다.

---
## 2026-12-22 13:06 ~ 13:14 (약 8분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `docs/stage-2-design (from main)` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 | 2 files changed, 375 insertions(+), 2 deletions(-) |
| 커밋 | `-` |

### 요청
- 2단계(인증 + 그룹) 설계 시작.

### 처리 결과
- architect 가 `docs/stages/stage-2.md` 를 작성했다(작업 T1~T12, AC1~AC28). 이메일 코드 로그인, 계정 없는 장보기 유지, 그룹 변경은 온라인 RPC 전용, 초대는 코드만, PR 2개로 분할하는 안이다.
- 메일 제한, 템플릿 제한, 심사 규칙, 키 폐기 일정, 패키지 버전을 공식 페이지와 대조했다. 검토하며 초대 추측 제한의 동시 요청 우회 방지, 그룹 이름 규칙 모순, 테이블 노출 정책 시행일을 바로잡았다.
- `docs/qa/stage-1-report.md` 의 AC23(CI)을 통과로 갱신했다.
- 미완료: 열린 질문 Q1~Q10 답변과 승인 대기. 커밋하지 않았다.

---
## 2026-12-22 13:14 ~ 13:31 (약 17분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `feature/stage-2a-auth (from docs/stage-2-design)` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 | 62 files changed, +5557 / -9 |
| 커밋 | `c3fb930` |

### 요청
- 2단계 설계를 추천안대로 확정하고 첫 PR(서버 권한 규칙 + 이메일 코드 로그인) 구현 시작.

### 처리 결과
- `supabase/migrations` 에 프로필·그룹·구성원·초대 테이블과 RLS, 쓰기 전용 RPC 를 만들었다. 앱에는 테이블 쓰기 권한을 주지 않는다.
- `lib/core/backend`, `lib/features/auth` 에 이메일 코드 로그인, 이름, 로그아웃, 계정 삭제를 구현했다. 세션은 보안 저장소에 두고, 인증이 실패해도 장보기는 동작한다.
- CI 에 로컬 Supabase 를 띄워 서버 규칙을 검사하는 `backend` job 을 추가했다. (자동 생성 파일 포함)
- Supabase CLI 3.7.0 을 설치하고 테스트 전용 시뮬레이터 "Nest Test" 를 만들었다.

---
## 2026-12-22 18:22 ~ 18:48 (약 26분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `feature/stage-2a-auth (from docs/stage-2-design)` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 | 21 files changed, +785 / -26 |
| 커밋 | `2626cd3` |

### 요청
- 초대 수락을 두 단계로 나눠 추측 제한 우회(AC11)를 수정하고, QA 를 통과하면 커밋 후 PR 병합.

### 처리 결과
- QA 가 URL 필터로 틀린 시도 기록만 되돌리는 우회를 찾았다. `register_invite_attempt` 로 코드를 먼저 기록하고 `accept_invite` 는 기록된 코드만 확인하게 나눴다. 공격을 재현하는 테스트를 `test_backend/access_test.dart` 에 추가했다.
- `private.clean_name` 과 `lib/core/text/visible_text.dart` 가 같은 규칙으로 보이지 않는 이름을 거부한다. `README.md` 에 진행 상황을 추가했다.
- 변경 규모에는 18:22 이전에 한 이름 정리·README 수정과 QA 테스트·보고서가 포함된다.
- reviewer 재검수 통과([차단] 0건), qa 통과 23, 실패 0, 미검증 1(CI). 상세는 `docs/qa/stage-2-report.md`.
- 미완료: 실제 메일 발송(AC27)과 Android(AC28) 확인은 2b 에서 진행.

---
## 2026-12-22 18:49 ~ 18:58 (약 9분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `docs/stage-2b-design (from main)` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 | 1 file changed, +183 / -68 |
| 커밋 | `-` |

### 요청
- 2a PR 을 병합하고 2b(그룹·초대 화면) 설계 시작.

### 처리 결과
- CI 통과를 확인하고 PR #3 을 `main` 에 병합했다. 병합 후 `main` 의 CI 도 통과했다.
- architect 가 `docs/stages/stage-2.md` 의 2b 부분을 구체화했다: 참여 두 요청의 상태별 동작, 로그아웃 때 그룹 캐시 정리, 화면과 테스트용 Key, 작업 T8a~T12b, AC29~AC33 추가.
- 설계를 실제 코드·서버 함수와 대조했다. 오프라인에서 이름 조회가 자동 재시도로 늦게 실패하는 2a 의 문제를 라이브러리 소스로 확인해 T8a 에 넣었다.
- 미완료: 열린 질문 Q11, Q12 와 승인 대기. 커밋하지 않았다.

---

## 2026-12-22 18:59 ~ 19:15 (약 16분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `feature/stage-2b-groups (from main)` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 | 56 files changed, 6180 insertions(+), 305 deletions(-) (커밋 기준, 미커밋 E2E 제외) |
| 커밋 | `f4d5813` |

### 요청
- 2단계 2b(그룹·초대 화면)를 추천안대로 구현. 도중에 이어서 할 수 있는 상태로 중단 요청.

### 처리 결과
- 입력 폼과 로그인 관문을 공용으로 빼고, 그룹 캐시·변경 명령·참여 흐름(`lib/features/groups/data`)과 목록·상세·초대·참여 화면을 추가했다. (자동 생성 파일 포함)
- `flutter test` 206개 통과. `test_backend` 는 화면 작업 전에 통과했고 그 뒤로 다시 실행하지 않았다.
- `integration_test/group_flow_test.dart` 를 새로 써서 시뮬레이터에서 통과. 이 파일과 기존 E2E 경로 변경은 아직 커밋하지 않았다.
- 미완료: 나머지 E2E(`app_smoke`, `shopping_flow`, `auth_flow`, `qa_offline_session`, `qa_reinstall`) 실행, 화면 눈으로 확인, README, reviewer, QA, PR·CI·병합.

---

## 2026-12-23 00:05 ~ 00:38 (약 33분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `feature/stage-2b-groups (from main)` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 | 21 files changed, +629 / -102 |
| 커밋 | `6cb31a6` |

### 요청
- 중단했던 2단계 2b 작업을 이어서 진행. QA 를 통과하면 PR 을 병합.

### 처리 결과
- 그룹 E2E 와 바뀐 화면 경로의 기존 E2E 를 시뮬레이터에서 모두 통과시키고, 화면 6개를 눈으로 확인했다. README 의 진행 상황을 고쳤다.
- reviewer 가 찾은 차단 1건을 고쳤다: 확인 창을 띄운 사이 로그인이 풀리면 창이 닫히지 않던 문제(`confirm_dialog.dart`, `group_screen.dart`, `invite_card.dart`).
- "갱신 끝남" 이 새 목록보다 먼저 도착해 잠깐 "그룹 없음" 으로 보일 수 있던 순서를 `group_cache.dart` 에서 바로잡았다.
- QA 통과 15 / 실패 0 / 미검증 2(AC27 실제 메일, AC28 Android. 미루기로 승인됨). QA 가 찾은 테스트 빈틈을 테스트 2개 파일로 보강했다.
- 특이사항: 브랜치를 전환하면 로컬 Supabase 의 로그인 메일 템플릿 연결이 끊길 수 있다(QA 보고서 E1). QA 의 E2E 는 따로 띄운 스택에서 실행했다.
- 미완료: PR 의 CI 확인과 병합.

---

## 2026-12-23 00:41 ~ 00:51 (약 10분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `docs/stage-3-design (from main)` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 | 2 files changed, +522 / -3 |
| 커밋 | `-` |

### 요청
- 2b 가 병합되면 3단계(동기화) 설계를 시작하고, 끝나면 요약해서 보고.

### 처리 결과
- 2b PR 의 CI 통과를 확인하고 병합했다(`8d8fe4d`). 병합 후 `main` 의 CI 도 통과.
- architect 가 `docs/stages/stage-3.md` 를 작성하고 `docs/architecture.md` 의 충돌 정책 링크, `updatedAt` 의미, `sync_*` 접두사를 보완했다. 두 곳 모두 "승인 대기" 로 표시.
- 구성원이 빠지는 모든 서버 경로가 `group_members.deleted_at` 을 채우는지, 설계가 쓰는 PowerSync SDK 2.6.5 기능이 소스에 있는지 대조했다.
- 특이사항: 시작 시각은 설계 작업을 시작한 시점이다(앞 기록에 이어진 작업).
- 미완료: 사용자 승인(열린 질문 Q1~Q6). 구현은 시작하지 않음.

---
## 2026-12-23 09:32 ~ 11:03 (약 91분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `feature/stage-3a-sync (from docs/stage-3-design)` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 | 66 files changed, +8284 / -835 |
| 커밋 | `7215aa7` |

### 요청
- 3단계 설계를 추천안대로 승인하고 구현 시작. QA 와 CI 를 통과하면 PR 병합.

### 처리 결과
- 3a(화면 변화 없음)를 구현했다. 서버는 `shopping_items` 와 충돌을 푸는 RPC, PowerSync 스트림을, 앱은 `lib/sync` 의 엔진·업로드 큐·계정별 데이터 보호와 `DriftGroupShoppingRepository` 를 만들었다.
- `test_backend/sync` 에서 실제 서버와 기기 2대를 흉내 내 충돌, 오프라인, 내보내기, 계정 전환을 확인한다. 이 휴대폰 목록의 테이블은 그대로다.
- reviewer 차단 0건. 권장 7건(연결 실패 뒤 재시도, 전송 중단, 거부 기록의 계정 구분, uuid 잠금 등)을 고치고 재검수를 통과했다.
- QA 가 찾은 차단 1건(시작 스크립트가 코드 없는 로그인 메일을 정상으로 판정)을 고치고 복구를 3회 확인했다.
- 설계와 달라진 점(거부 기록의 컬럼, `SyncState` 필드)은 `docs/stages/stage-3.md` 에 반영했다. 변경 규모에는 설계 문서와 자동 생성 파일이 포함된다.
- 미완료: PR 의 CI 확인과 병합, 3b(화면 연결), 3c(담당자·가져오기·개발 서버).

---

## 2026-12-23 11:03 ~ 11:16 (약 13분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `feature/stage-3b-shopping-ui (from main)` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 | 65 files changed, +3232 / -2046 |
| 커밋 | `aca03fb` |

### 요청
- 승인된 3단계 구현 계속(3b: 화면 연결).

### 처리 결과
- T9: 그룹 화면이 임시 사본(`cache_groups`) 대신 동기화된 테이블을 읽는다. 변경은 결과가 도착할 때까지 최대 10초 기다리고, 늦으면 안내한다. 앱이 켜지면 동기화를 시작한다.
- T10·T11: `DriftListDirectory` 와 `cache_current_list` 로 볼 목록을 고르고 기억한다. 보던 그룹이 사라지면 다른 그룹이 아니라 이 휴대폰 목록으로 바꾸고 알린다. 엔진은 데이터를 비우기 전에 주인을 숨긴다.
- 변경 규모에는 자동 생성 파일이 포함된다. 시작 시각은 3a 기록이 끝난 시점이다.
- 미완료: T12(동기화 상태 줄), T13(로그아웃 때 보내지 못한 변경), 바뀐 iOS 통합 시험 실행, 설계와 달라진 점의 문서 반영, 검수·QA·PR.

---
## 2026-12-24 11:37 ~ 12:38 (약 61분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `feature/stage-3b-shopping-ui (from main)` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 | 55 files changed, +2639 / -243 |
| 커밋 | `58c6d3d` |

### 요청
- 3b 를 이어서 진행하고, QA 와 CI 를 통과하면 PR 을 병합. 병합되면 3c 시작.

### 처리 결과
- T12: 그룹 목록 위에 동기화 상태를 한 줄로 보인다(`SyncNoticeNotifier`, `SyncStatusBar`). 거부된 추가는 이 휴대폰 목록에 담을 수 있다.
- T13: 로그아웃은 보내지 못한 변경을 5초까지 보내 보고, 남으면 버릴지 묻는다. 세는 것과 숨기는 것을 한 트랜잭션(`OwnerRecord.hide`)으로 묶어 그 사이에 쓴 변경이 묻지 않고 버려지지 않게 했다.
- reviewer 차단 1건(세션이 끊길 때 다른 그룹으로 넘어갈 수 있음)과 권장 9건, QA 차단 2건(내보내진 뒤 거부된 변경을 볼 수 없음, 250줄 초과)을 고치고 재확인했다.
- 설계와 달라진 점은 `docs/stages/stage-3.md` 의 "구현하며 바꾼 것(3b)" 에 적었다. 변경 규모에는 자동 생성 파일이 포함된다.
- 미완료: PR 의 CI 확인과 병합, 3c(담당자·가져오기·개발 서버). 실제 기기와 Android 는 확인하지 못했다.

---
## 2026-12-24 12:43 ~ 16:28 (약 225분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `feature/stage-3c-assignee-import (from main)` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 | 41 files changed, +3287 / -78 |
| 커밋 | `8c3e979` |

### 요청
- 3b 가 병합되면 3c 를 시작하고, 구현이 끝나면 요약. 3c PR 도 QA 를 통과하면 병합.

### 처리 결과
- T14: 그룹 물건의 담당자를 고르고 목록과 체크박스 라벨에 보인다. 수정은 시트를 연 때와 달라진 값만 한 트랜잭션으로 저장해, 그사이 다른 사람이 바꾼 값을 덮지 않는다.
- T15: 이 휴대폰 목록을 그룹으로 복사한다(`DriftDeviceListImporter`). 원본과 새 id 의 짝을 `local_shopping_copies` 에 남겨 여러 번 해도 겹치지 않는다. 서버가 거부한 것을 다시 담을 때도 원본이 있으면 늘지 않는다.
- T16: 화면과 두 번째 기기를 함께 쓰는 `integration_test/sync_flow_test.dart` 를 추가했다.
- reviewer 차단 2건과 권장 6건, QA 권장 4건 중 3건을 고쳤다. 나머지 1건(가져온 완료 항목의 순서)은 서버가 완료 시각을 정하는 설계의 결과라 `docs/stages/stage-3.md` 에 적었다.
- 전체 시험 404개 통과. 사용량 한도로 13시대부터 16:21 까지 작업이 멈춰 있었다. 변경 규모에는 자동 생성 파일이 포함된다.
- 미완료: T17(개발 서버, AC27, AC29)은 사용자 준비물이 필요하다. 그 전에는 3c 를 병합하지 않는다.

---
## 2026-12-24 22:35 ~ 22:49 (약 14분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `feature/stage-3c-assignee-import (from main)` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 | 5 files changed, +1744 / -3 |
| 커밋 | `bd15205` |

### 요청
- 개발 서버 점검 도구를 만들고 4단계(공유 가계부) 설계를 시작.

### 처리 결과
- `tool/check_dev_project.dart` 를 추가했다. 로그인 설정, 비로그인과 다른 그룹의 읽기·쓰기 차단, 메일 템플릿 2개, 동기화 범위를 확인하고 점검용 계정을 지운다. 로컬 서버에서 모든 항목이 통과했다.
- 일부러 틀린 응답을 주는 `test_backend/check_dev_project_test.dart` 21개로 도구가 결함을 찾는지 확인했다. 전체 시험 425개 통과.
- reviewer 차단 3건을 고쳤다. 프로필 권한이 잘못된 서버에서 쓰고 있는 계정을 새 계정으로 보고 지울 수 있던 문제가 가장 컸다. 가입이 처음 확인된 시각으로 판단하게 바꿨다.
- `docs/stages/stage-4.md` 초안을 썼다(변경 규모에 포함, 승인 전이라 커밋하지 않음). 삭제한 그룹의 이름과 항목이 서버에 남는 기존 문제를 찾아 Q10 으로 넣었다.
- 미완료: 4단계 Q1~Q10 승인, 실제 개발 서버에서 도구 실행(사용자 준비물 필요).

---
## 2026-12-24 22:50 ~ 22:50 (약 0분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `feature/stage-3c-assignee-import (from main)` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 | 3 files changed, +565 / -2 |
| 커밋 | `d81ba89` |

### 요청
- 4단계 설계를 Q1~Q10 모두 추천안으로 확정.

### 처리 결과
- `docs/stages/stage-4.md` 를 승인 상태로 바꾸고, Q10(그룹을 닫을 때 서버의 이름과 내용을 바로 지움)을 결정 4, 서버 스키마, T2, AC4 에 반영했다.
- `docs/architecture.md` 의 충돌 정책에 가계부 링크를 더하고, `docs/stages/stage-3.md` 의 3c 상태를 현재에 맞췄다.
- 미완료: 4단계 구현은 3c 병합 뒤에 시작한다. 3c 는 실제 메일과 개발 서버 확인(AC27)이 남았다.

---
## 2026-12-24 23:19 ~ 2026-12-25 00:01 (약 42분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `feature/market-design (from feature/stage-3c-assignee-import)` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 | 122 files changed, +3998 / -496 |
| 커밋 | `cd4b53d` |

### 요청
- 승인한 "동네 시장과 우리집" 시안을 앱에 적용.
- QA 를 통과하면 커밋하고 PR 을 만든 뒤 화면 스크린샷을 보여 달라는 요청.

### 처리 결과
- 공통 테마(`lib/core/theme`)와 직접 그린 SVG(`assets/art`)를 추가하고 장보기, 그룹, 로그인, 계정 화면에 적용했다. 서버, DB, 동기화는 바꾸지 않았다. `flutter_svg` 와 Black Han Sans 글꼴(OFL)을 새로 넣었다(바이너리 1개).
- 물건 그림은 이름으로 고르고(`ItemArt`), 구성원 얼굴은 가족 호칭이면 사람, 아니면 동물로 정한다(`MemberAvatar`).
- reviewer 차단 1건(초대 코드 글꼴)과 권장 사항을 고쳐 재검수를 통과했다. QA 에서 실패한 진행 막대 바탕과 글자 명암비를 고치고 전체 시험 554개와 시뮬레이터 화면을 다시 확인했다.
- 특이사항: 시안과 달리 접힌 간판에 남은 개수가 없고, 구성원은 관리 메뉴와 긴 이름 때문에 세로 목록이다.
- 미완료: Android, 실제 기기, VoiceOver 확인. 3c PR 이 먼저 병합돼야 한다.

---
## 2026-12-28 10:13 ~ 10:14 (약 1분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `feature/stage-3c-assignee-import (from main)` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 | 5 files changed, +151 / -52 |
| 커밋 | `82728ec` |

### 요청
- 프로젝트 README 를 가시성 있게, 개조식으로 수정.

### 처리 결과
- `README.md` 를 화면, 기능, 진행 상황, 시작하기, 구조, 검사, 문서 순서로 다시 쓰고 문장을 개조식으로 바꿨다. 실행 명령과 검사 방법은 표로 묶고, 가끔 쓰는 내용은 접어 두었다.
- 새 디자인 화면 4장을 `docs/images` 에 넣었다(바이너리 4개).
- 가계부는 아직 없으므로 첫머리에 "개발 예정" 으로 표시하고, 진행 상황에 5, 6단계를 더했다.
- 내부 링크, 이미지 경로, 배지 주소를 확인했다.

---

## 2026-12-30 16:51 ~ 17:24 (약 33분)

| 항목 | 내용 |
| --- | --- |
| 브랜치 | `feature/stage-4a-ledger-sync (from feature/stage-3c-assignee-import)` |
| 작업 디렉터리 | `/Users/kihwan/etc/nest` |
| 변경 규모 | 49 files changed, +7575 / -906 |
| 커밋 | `5e9dee1` |

### 요청
- 3c 가 준비물을 기다리는 동안 4a(가계부 서버·동기화·계산·저장)를 먼저 시작.
- QA 를 통과하면 커밋하고 PR 을 만들어 달라는 요청.

### 처리 결과
- 서버에 지출·송금 테이블과 `apply_ledger_changes` 를 추가했다. 옛 금액을 보고 고친 변경은 `revision` 으로 가려 거부하고, 나간 구성원의 이름을 보관하며, 닫힌 그룹의 내용은 지운다.
- 앱에는 똑같이 나누기, 정산 제안, `DriftLedgerRepository` 를 추가했다. 화면은 없다(자동 생성 파일 포함).
- 두 기기 충돌, 재전송, 구성원 변경, 계정 전환, 업그레이드 시험을 추가했다. 10,000건의 잔액 계산은 27~42ms 다.
- reviewer 차단 0. QA 에서 시험용 가짜 키가 비밀값 검색에 걸려 고치고 다시 확인했다.
- 특이사항: 가계부가 생기기 전에 나간 사람은 지금 이름이 옛 그룹에 보인다. 원격에 적용하기 전에 사용자가 정한다.
- 미완료: 화면(4b·4c), 원격 적용, CI 확인. 3c PR 이 먼저 병합돼야 한다.

---
