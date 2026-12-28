# Stage 2 — 인증 + 그룹

> 상태: **2a 병합됨. 2b 구현·QA 통과**(2026-12-23, Q11·Q12 추천안). AC27·AC28 은 T12 로 남음. AC27 의 시점은 2026-12-23 에 "3단계 구현 전" 에서 **개발 서버 배포와 3c 병합 전**으로 바꿨다([stage-3 Q1](stage-3.md)). 2단계 전체 방향은 2026-12-22 승인됨. 외부 사실의 확인일은 모두 2026-12-22 이다.
> 관련: [architecture.md](../architecture.md), [ADR 001](../decisions/001-sync-engine.md), [stage-1.md](stage-1.md), [Stage 1 QA](../qa/stage-1-report.md)

## 목표

이메일 코드로 로그인해 그룹을 만들고 초대 코드로 구성원을 모으며, 구성원이 아닌 사람의 접근을 서버가 거부하게 한다.

## 범위

- 이메일 6자리 코드 로그인, 로그아웃, 표시 이름, 앱 내 계정 삭제
- 그룹 생성·이름 변경·삭제, 구성원 목록, 탈퇴, 내보내기, 소유권 넘기기
- 초대 코드 발급·복사·취소·참여
- Supabase 스키마, RLS, RPC 와 서버 규칙 테스트(CI 포함)
- 그룹 정보의 로컬 캐시(오프라인 조회), 세션 보안 저장

## 범위 밖

- 장보기 항목의 공유·이전, PowerSync 연결, publication (3단계)
- 초대 링크, Apple·Google 로그인, 비밀번호, 프로필 사진, 이메일 변경
- 운영 프로젝트, 스토어 심사 준비, 계정 삭제 요청 웹 페이지 (6단계)

### 단계 나누기

한 번에 검수하기에는 크므로 **PR 2개로 나눈다.** 문서와 AC 는 하나로 유지한다.

| PR | 내용 | 작업 | 끝났을 때 |
| --- | --- | --- | --- |
| 2a (병합됨) | 서버 스키마·권한·테스트, 로그인·계정 | T1~T7 | 로그인, 이름 저장, 로그아웃, 계정 삭제가 된다 |
| 2b | 그룹·초대 화면, 캐시, E2E | T8~T11 (T12 는 Q11) | 두 계정이 한 그룹에 모인다 |

두 PR 모두 로컬 Supabase(Docker)로 개발·검증하므로 **사용자의 계정·도메인 준비를 기다리지 않는다.** 실제 휴대폰에서 쓰려면 준비가 필요하다(AC27).

## 설계

### 결정 1: 로그인은 이메일 코드(OTP) 하나로 시작한다

| 방식 | 비용·준비 | 장점 | 문제 | 판단 |
| --- | --- | --- | --- | --- |
| **이메일 코드** | 도메인 + SMTP | 딥링크 불필요, 다른 기기에서 메일을 봐도 됨, 비밀번호 없음 | 메일 도착을 기다림 | **채택** |
| 매직 링크 | 같음 | 탭 한 번 | 앱으로 돌아올 딥링크 필요, 다른 기기에서 열면 실패 | 제외 |
| 비밀번호 | 확인·재설정 메일에 같은 준비 | 익숙함 | 재설정 흐름과 유출 위험 추가 | 제외 |
| Google | 무료 콘솔 설정(미확인) | 빠름 | iOS 심사에서 동등한 다른 로그인 필요 | 6단계 검토 |
| Apple | Apple 유료 계정 필요로 판단(아래) | iOS 에서 빠름 | 삭제 시 토큰 폐기 구현 | 6단계 검토 |

근거:

- **심사 4.8**: 제3자·소셜 로그인을 쓰면 데이터 수집을 이름·이메일로 제한하고 이메일 숨기기를 지원하는 동등한 로그인도 제공해야 한다. 자체 계정 시스템만 쓰면 예외다. 이메일 코드만 쓰는 우리는 예외에 해당한다고 판단한다. **심사 5.1.1(v)**: 계정을 만들 수 있으면 앱 안에서 삭제도 할 수 있어야 한다. [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- 계정 삭제는 비활성화로 대신할 수 없고, 재확인 단계는 허용된다. Sign in with Apple 을 쓰면 토큰을 폐기해야 한다. [Account deletion](https://developer.apple.com/support/offering-account-deletion-in-your-app/) Google Play 는 앱 내 경로와 함께 **웹 링크**도 요구한다. [Play 정책](https://support.google.com/googleplay/android-developer/answer/13327111)
- Apple 유료 계정은 연 99 USD. [Program](https://developer.apple.com/programs/whats-included/) Sign in with Apple 이 무료 계정(Personal Team)에서 안 된다는 명시적 문장은 찾지 못했다(**미확인**). 이메일 코드에는 유료 계정이 필요 없다.
- **Supabase 기본 메일은 실사용할 수 없다**: 프로젝트 팀원 주소로만, 시간당 2통. 자체 SMTP 를 붙이면 모든 주소로 보내고 기본 한도는 시간당 30통(대시보드에서 설정한 경우). [SMTP](https://supabase.com/docs/guides/auth/auth-smtp)
- **코드 메일에는 템플릿 수정이 필요하다**: `{{ .Token }}` 을 넣어야 한다. 2026-06-03 이후 만든 Free 프로젝트는 기본 메일을 쓰는 동안 템플릿을 바꿀 수 없다. 자체 SMTP 를 붙이면 풀린다. [OTP](https://supabase.com/docs/guides/auth/auth-email-passwordless), [템플릿](https://supabase.com/docs/guides/auth/auth-email-templates)
- SMTP 후보는 Resend Free(하루 100통, 월 3,000통). [가격](https://resend.com/pricing) 도메인을 인증하지 않으면 본인 주소로만 보낼 수 있어 **도메인이 필요하다.** [Resend](https://resend.com/docs/knowledge-base/403-error-resend-dev-domain)

설정: 코드 유효 시간 10분(기본 1시간), 재요청 60초(기본값). `Magic link or OTP` 와 `Confirm sign up` 템플릿에서 링크를 빼고 코드만 넣는다. 확인 요청은 IP 당 5분에 30회로 제한된다. [Rate limits](https://supabase.com/docs/guides/auth/rate-limits)

### 결정 2: 계정 없이도 장보기를 계속 쓸 수 있다

stage-1 에서 미룬 질문의 답이다. 계정은 **그룹을 쓸 때만** 요구한다. 심사 5.1.1(v)도 계정이 꼭 필요하지 않은 기능은 로그인 없이 쓰게 하라고 요구하고, local-first 원칙에도 맞는다.

| 상황 | `local_shopping_items` | 그룹 캐시 | 세션 |
| --- | --- | --- | --- |
| 로그아웃 | 그대로 둔다 | 비운다 | 이 기기에서만 제거. 오프라인에서도 된다 |
| 다른 계정으로 로그인 | 그대로 둔다 | 비우고 새로 받는다 | 교체 |
| 계정 삭제 | 그대로 둔다. 확인 창에 "이 기기의 목록은 남습니다" 표시 | 비운다 | 제거 |
| 서버가 세션을 거부 | 그대로 둔다 | 비운다 | 제거, "다시 로그인해 주세요" |

로컬 목록은 **계정이 아니라 기기에 속한다.** 같은 기기를 쓰는 다른 사람에게도 보인다. 3단계에서는 "이 기기 목록"과 그룹 목록이 오래 공존한다. 따라서 stage-1 의 "이전 후 로컬 테이블 정의 제거"는 하지 않는다.

### 결정 3: 그룹 변경은 온라인 전용, 조회는 로컬 캐시

| 비교 | **A. 캐시 + 온라인 RPC (채택)** | B. PowerSync 를 2단계로 당김 | C. 오프라인 변경 큐 직접 구현 |
| --- | --- | --- | --- |
| UI 는 로컬 DB 만 읽는다 | 지킴 | 지킴 | 지킴 |
| 오프라인 | 조회만 | 조회만(참여는 서버 확인 필요) | 생성은 가능하나 거부 시 되돌려야 함 |
| 3단계에서 버릴 것 | 캐시 테이블과 갱신 코드(T8b 의 일부) | 없음 | 큐 전체 |
| 위험 | 작음 | 인증·권한·동기화 문제가 섞임 | 큼 |

- 그룹 생성·초대·참여·탈퇴는 **권한 자체를 바꾸는 일**이라 서버 판정이 먼저다. "쓰기는 로컬에 먼저" 규칙의 **명시적 예외**로 두며, 3단계 이후에도 온라인 RPC 로 유지한다. 사용자가 승인했다(Q3).
- 흐름은 `RPC 성공 → 서버에서 내 그룹 전체 조회 → 한 트랜잭션으로 캐시 교체 → watch → UI`. RPC 응답을 화면에 직접 넣지 않는다.
- 갱신 시점: 그룹 목록·상세 진입, 그룹 화면이 맨 위일 때의 앱 복귀, 당겨서 새로고침, 변경 성공 뒤. 실시간이 아니므로 다른 사람의 변경은 다음 갱신 때 보인다.
- 캐시는 `cache_*` 이름의 localOnly 테이블에 둔다. 사용자 원본인 `local_*` 과 달리 **언제 지워도 서버에서 복구된다.** 3단계 synced 이름(`profiles`, `groups`, `group_members`)은 비워 둔다.

**캐시 수명과 순서** (2b 확정)

| 사건 | 담당 | 규칙 |
| --- | --- | --- |
| 로그아웃, 세션 거부, 계정 삭제, 로그아웃 상태로 앱 시작 | `SupabaseAuthRepository` | `AppDatabase.clearServerCache()` 로 `cache_*` 전체를 한 트랜잭션에서 비운다. 그룹 화면을 연 적이 없으면 그룹 저장소가 만들어지지 않으므로 그룹 쪽에 맡기면 안 지워진다. 지금처럼 트랜잭션 안에서 로그인 상태면 건너뛴다 |
| 계정 전환 직후 | `GroupRepository` | 행의 `account_id` 를 SQL 조건으로 걸러 이전 행을 숨기고, 갱신할 때 **계정과 무관하게 전부 지운 뒤** 새로 넣는다 |
| 늦은 응답 | `GroupRepository` | 쓰는 트랜잭션 안에서 요청한 사용자 id 가 현재 id 와 다르면 버린다 |
| 갱신끼리, 갱신과 변경이 겹침 | `GroupRepository` | 갱신을 시작할 때 번호를 매기고 **이미 반영한 번호보다 큰 것만** 쓴다. 변경 뒤에는 항상 새 갱신을 시작하므로, 변경 전에 떠난 갱신이 늦게 와도 덮지 못한다 |

갱신은 `groups` 에 `group_members(..., profiles(display_name))` 를 묶은 **조회 1회**로 해서 그룹과 구성원의 시점을 맞춘다. 나간 구성원은 `group_members.deleted_at=is.null` 로 뺀다(RLS 는 나간 행도 보여 준다). `postgrest` 2.9.2 소스는 GET 이 끊기면 1·2·4초 간격으로 3번 재시도하므로 `retry(enabled: false)` 로 꺼서 오프라인 표시를 늦추지 않는다.

**3단계로 넘어갈 때**: 버리는 것은 `cache_groups`·`cache_group_members`, 갱신 코드와 번호, 갱신 상태 표시다(`cache_profiles` 는 3단계에서 결정). 남기는 것은 서버 스키마·RLS·RPC, 인증, `GroupRepository` 의 변경 명령과 `watchGroups`, 화면과 Key 다. "아직 공유되지 않아요" 안내는 지운다.

### 결정 4: 쓰기는 모두 RPC, 테이블은 읽기만 허용한다

- 앱 역할(`authenticated`)에는 테이블 쓰기 권한을 주지 않는다. "소유자는 1명", "인원 제한" 같은 규칙은 여러 행을 함께 봐야 해서 행 단위 정책으로 표현하기 어렵다.
- **RLS 재귀 회피**: `group_members` 정책이 자기 자신을 조회하면 오류 `42P17` 이 난다. 멤버십 조회는 노출하지 않는 `private` 스키마의 `security definer` 함수로 뺀다. 모든 definer 함수에 `search_path = ''`, 정책에는 `to authenticated` 와 `(select ...)` 감싸기를 쓴다. [RLS](https://supabase.com/docs/guides/database/postgres/row-level-security)
- RPC 는 호출되는 것이 목적이라 `public` 의 `security definer` 로 둔다. 공식 문서는 노출 스키마의 definer 를 피하라고 하므로 **의도한 예외**다. 대신 함수마다 첫 줄에서 `private.require_user()` 를 부르고, `execute` 를 `public`·`anon` 에서 회수한 뒤 `authenticated` 에만 주며, 허용 목록을 테스트로 고정한다(AC8). 함수 실행 권한은 기본이 전체 공개다. [Functions](https://supabase.com/docs/guides/database/functions)
- 새 프로젝트에서는 2026-05-30 부터(기존 프로젝트는 2026-10-30 부터) 새 `public` 테이블이 Data API 에 자동 노출되지 않는다. 마이그레이션에서 필요한 `grant` 를 직접 쓴다. [변경 공지](https://supabase.com/changelog/45329-breaking-change-tables-not-exposed-to-data-and-graphql-api-automatically)

### 결정 5: 초대는 코드만

유니버설 링크에는 소유한 도메인과 Associated Domains 가 필요하고, Personal Team 은 이를 지원하지 않는다. [Flutter 문서](https://docs.flutter.dev/cookbook/navigation/set-up-universal-links) 커스텀 스킴(`nest://`)은 다른 앱이 같은 스킴을 등록할 수 있어 쓰지 않는다. 코드는 메신저에 붙여 넣으면 되고, 나중에 링크가 같은 코드를 담으면 서버는 바뀌지 않는다. 링크는 6단계에서 검토한다.

| 항목 | 규칙 |
| --- | --- |
| 형식 | 8자, 0~9 와 A~Z 에서 I·L·O·U 제외(32종). 표시는 `ABCD-EFGH`. 입력은 대소문자·공백·하이픈을 무시하고 O→0, I·L→1 로 바꾼다 |
| 추측 공격 | 32^8 ≈ 1.1조 가지. 계정당 1시간에 10회 틀리면 차단. 유효 코드가 1,000개여도 한 계정이 1시간에 맞힐 확률은 약 1억분의 1 |
| 만료·횟수 | 7일, 최대 10명. 그룹 정원 20명 |
| 취소 | 소유자가 취소하거나 재발급하면 즉시 무효. 유효 코드는 그룹당 1개. 구성원을 내보내면 자동 취소(같은 코드로 재참여 방지) |
| 응답 | 없음·만료·취소·횟수 초과를 구분하지 않고 `invalid` |
| 저장 | 평문. 소유자가 다시 볼 수 있어야 하고, 짧은 코드는 해시해도 전수 계산이 가능하다. 테이블은 앱에서 읽을 수 없다 |

**참여는 두 요청으로 나눈다**(2026-12-22 QA 에서 우회를 찾아 변경, 사용자 승인).

1. `register_invite_attempt(code)`: 코드를 시도 기록에 남긴다. 코드가 맞는지는 알려주지 않고, 1시간에 10건을 넘으면 기록하지 않고 `false` 를 돌려준다.
2. `accept_invite(member_id, code)`: 기록된 코드만 확인한다. 기록이 없으면 초대를 조회하기 전에 `attempt_required` 로 거부한다. 맞는 코드의 기록은 지워 횟수로 세지 않는다.

PostgREST 는 함수가 끝난 뒤 URL 의 필터를 적용하고, 필터가 오류를 내면 트랜잭션을 되돌린다. 처음 설계처럼 한 요청에서 확인과 기록을 같이 하면, 결과가 `invalid` 일 때만 오류를 내는 필터로 틀린 기록만 지울 수 있었다. 나누면 2번을 되돌려도 1번 기록이 남고, 1번을 되돌리면 2번이 거부된다. 함수 안에서는 URL 의 필터를 볼 수 없어 필터를 거부하는 방법은 쓸 수 없다. **앞으로도 되돌려지면 안 되는 기록은 그 결과를 알려주는 요청과 분리한다.**

횟수를 세기 전에 **사용자 단위 잠금**(`pg_advisory_xact_lock`)을 잡는다. 잠그지 않으면 요청을 동시에 보내 10회 제한을 넘길 수 있다. 1인당 그룹 10개 제한(`create_group`, `accept_invite`)도 같은 잠금으로 지킨다.

### 결정 6: 세션과 오프라인 시작

- `supabase_flutter` 는 세션을 기본으로 `shared_preferences` 에 저장한다. [pub.dev](https://pub.dev/packages/supabase_flutter) refresh token 은 만료되지 않으므로 [Sessions](https://supabase.com/docs/guides/auth/sessions) `LocalStorage` 를 구현해 iOS Keychain / Android 보안 저장소로 바꾼다. 접근 조건은 `first_unlock_this_device`.
- 앱을 지워도 Keychain 항목이 남을 수 있고 Apple 문서에 정해진 동작이 없다. [Apple 포럼](https://developer.apple.com/forums/thread/36442) 앱 폴더에 임의의 설치 ID 를 두고 저장 키에 섞어, 재설치하면 이전 세션을 쓰지 않게 한다.
- access token 은 기본 1시간이다. v2.18.5 소스에서 토큰 갱신이 네트워크 오류로 실패하면 세션을 유지하고, 서버가 거부하면 세션을 지우고 `signedOut` 을 낸다. [gotrue_client.dart](https://github.com/supabase/supabase-flutter/blob/supabase_flutter-v2.18.5/packages/gotrue/lib/src/gotrue_client.dart) 따라서 **만료된 토큰으로 오프라인 시작해도 로그인 상태와 캐시가 유지된다**(AC20 으로 확인). 로그아웃은 로컬 제거가 먼저이고 서버 호출이 나중이다(같은 소스). 서버 호출이 실패해도 앱은 로그아웃된 것으로 본다.
- 보안 저장소 오류는 초기화에서 예외로 나온다. 장보기 화면은 인증 초기화를 **기다리지 않으며**, 실패하면 계정 영역에만 오류와 다시 시도를 보인다.
- `detectSessionInUri: false`. 링크 로그인을 쓰지 않으므로 외부 링크로 세션이 바뀌는 길을 닫는다.

### 폴더 구조

```
supabase/       # CLI 설정, migrations/, templates/(코드 메일), tests/database/*_test.sql(pgTAP)
test_backend/   # 실제 HTTP + 로컬 Supabase. 기본 `flutter test` 에 포함되지 않음
lib/                 # (+) 는 2b 에서 추가, (~) 는 2b 에서 수정
  core/backend/      backend_config, backend_client, secure_session_storage(설치 ID 포함), (+) offline_error
  core/db/           (~) app_database: 테이블 2개, clearServerCache
  core/text/         (~) visible_text: 200 코드포인트 상한
  core/widgets/      (+) single_field_form: 2a 의 auth_form 을 옮긴 것, pop_if_current
  features/auth/
    domain/          auth_status, email_address, display_name, auth_repository
    data/            (~) supabase_auth_repository, (~) auth_error_mapper, unavailable_auth_repository, profile_cache_table
    presentation/    (~) account_screen, auth_notifier, auth_messages, widgets/ (+) signed_in_gate
  features/groups/   (+) 전부
    domain/          group(GroupMember·Invite 포함), group_name, invite_code, group_repository
    data/            supabase_group_repository, group_rpc, invite_joiner, group_error_mapper, group_cache, group_cache_tables
    presentation/    groups_screen, group_screen, groups_notifier, group_messages,
                     widgets/(group_name_form, join_group_form, invite_card, member_tile, confirm_dialog, group_notices, groups_body)
```

의존 규칙(`import_rules_test.dart`, 변경 없음): `supabase_flutter` 는 `lib/core/backend` 와 `features/*/data` 만, `flutter_secure_storage` 는 `lib/core/backend` 만. Supabase 타입은 domain·presentation 으로 나가지 않는다.

**groups 가 로그인 상태에 반응하는 방법**: 로그인 상태 provider 는 `auth/data`·`auth/presentation` 에 있어 groups 가 import 할 수 없다. 조립 파일인 `app_router.dart` 가 `SignedInGate`(auth)로 감싸고 **사용자 id 만** 그룹 화면에 넘긴다. 새 예외나 provider 이동이 필요 없고 groups 는 auth 를 전혀 import 하지 않는다. 화면은 `ValueKey(userId)` 로 묶어 계정이 바뀌면 새로 만든다. 그룹 저장소는 auth 저장소와 같은 `backendClientProvider` 의 클라이언트에서 현재 사용자 id 를 읽는다.

### 핵심 클래스·인터페이스 시그니처

```dart
// core/backend/backend_config.dart
// BackendConfig: Uri url, String publishableKey
// static BackendConfig? fromEnvironment(): 값이 없으면 null. 로그인만 꺼지고 장보기는 동작
@Riverpod(keepAlive: true, retry: noRetry)
Future<SupabaseClient?> backendClient(Ref ref); // 장보기 provider 는 이 값을 기다리지 않음
// features/auth/domain
sealed class AuthStatus {} // AuthUnavailable | SignedOut({bool expired}) | SignedIn({String userId, String email})
// 값 타입: EmailAddress(공백 제거, 소문자), DisplayName(최대 20자). 둘 다 static tryParse(String) → 위반 시 null
enum AuthFailure { offline, invalidCode, rateLimited, unknown } // AuthFailureException 에 담아 던짐
abstract interface class AuthRepository {
  Stream<AuthStatus> watchStatus();
  Future<void> sendCode(EmailAddress email);
  Future<void> verifyCode(EmailAddress email, String code);
  Stream<String?> watchDisplayName(); // 캐시. 없으면 이름 입력 화면
  Future<void> refreshProfile();
  Future<void> saveDisplayName(DisplayName name);
  Future<void> signOut(); // 캐시까지 비움
  Future<void> deleteAccount();
}
// auth/presentation: AuthNotifier(명령은 AuthFailure? 를 돌려줌), displayName, signedInUserId, profileRefresh

// ---- 아래는 2b 에서 추가 ----
// core/backend/offline_error.dart: 시간 초과·소켓·http 끊김·상태 코드 없는 AuthRetryableFetchException
bool isOfflineError(Object error); // auth·groups 의 오류 분류가 같이 쓴다
// core/db/app_database.dart
Future<void> AppDatabase.clearServerCache(); // 이름이 cache_ 로 시작하는 테이블만 비움
// features/auth/presentation/widgets/signed_in_gate.dart
// 준비 중·설정 없음·로그아웃·이름 없음이면 title 이 있는 화면을 직접 그리고, 이름까지 있으면 builder 를 부른다
SignedInGate({required String title,
  required Widget Function(BuildContext, SignedIn user, String name) builder});

// features/groups/domain (엔티티는 freezed)
enum GroupRole { owner, member }
// Group: String id, String name, GroupRole myRole, List<GroupMember> members(소유자 먼저, 이름순)
// GroupMember: String userId, String displayName, GroupRole role
// Invite: InviteCode code, DateTime expiresAt, int remainingUses
// 값 타입: GroupName(최대 30자), InviteCode(정규화, String get formatted). static tryParse(String)
typedef NewGroupIds = ({String groupId, String memberId});
enum GroupFailure { offline, signedOut, notAllowed, ownerMustTransfer, invalidInvite, rateLimited,
  groupFull, limitReached, unknown } // GroupFailureException 에 담아 던짐
enum GroupRefresh { idle, running, done, offline, failed } // 이 실행에서의 마지막 갱신 상태
abstract interface class GroupRepository {
  Stream<List<Group>> watchGroups(String userId); // 로컬 캐시만 읽음
  Stream<GroupRefresh> watchRefresh(String userId); // Stream.multi. 구독하면 현재 상태부터
  Future<void> refresh();
  NewGroupIds newGroupIds(); // UUID v7 두 개
  Future<void> create(GroupName name, NewGroupIds ids); // 재시도에 같은 ids
  Future<void> rename(String groupId, GroupName name);
  Future<Invite> getOrCreateInvite(String groupId, {bool renew = false});
  Future<void> revokeInvite(String groupId);
  Future<String> join(InviteCode code); // 그룹 id. 두 요청과 재시도 순서를 안에서 처리
  Future<void> leave(String groupId);
  Future<void> removeMember(String groupId, String userId);
  Future<void> transferOwnership(String groupId, String userId);
  Future<void> delete(String groupId);
}
// features/groups/data
@Riverpod(keepAlive: true, retry: noRetry)
Future<GroupRepository> groupRepository(Ref ref); // SignedInGate 안에서만 읽으므로 '설정 없음' 구현은 만들지 않음
// features/groups/presentation
typedef GroupResult<T> = ({T? value, GroupFailure? failure, bool refreshed});
@Riverpod(retry: noRetry)
class GroupsNotifier { Stream<List<Group>> build(String userId); /* refresh 와 명령별 메서드 */ }
@Riverpod(retry: noRetry)
Stream<GroupRefresh> groupRefresh(Ref ref, String userId);
```

- Notifier 는 저장소를 먼저 변수에 담고 `명령 → refresh` 를 이어서 한다. 화면이 닫혀 provider 가 정리돼도 요청과 갱신은 끝까지 진행된다. 갱신만 실패하면 `failure` 는 null, `refreshed` 는 false 다.
- `create_group` 은 두 id 가 모두 같아야 같은 요청으로 본다. 시트를 열 때 한 번 만들어 유지한다. 응답을 못 받은 뒤 **이름을 고쳐 재시도하면 서버는 처음 이름을 유지**하므로, 성공 뒤 `rename` 을 이어서 보낸다(값이 같으면 서버가 아무것도 바꾸지 않는다).
- `not_authenticated` 를 받으면 2a 처럼 클라이언트를 로그아웃시키고 `signedOut` 을 던진다. auth 저장소가 이를 듣고 캐시를 비운다.
- `leave`·`delete` 의 재시도가 `not_allowed` 이면 갱신해 보고, 그 그룹이 사라졌으면 성공으로 본다(응답만 유실된 경우). 나머지 `not_allowed` 도 갱신한 뒤 알린다.
- 초대 코드는 캐시에 저장하지 않는다. 일회성 명령 결과로만 보여 주므로 "UI 는 로컬 DB 만" 의 대상인 지속 데이터가 아니다.

### 서버 스키마

모든 `id` 는 uuid 단일 기본 키다. PowerSync 가 텍스트 `id` 하나를 요구하고 복합 키를 지원하지 않기 때문이다. [Client ID](https://docs.powersync.com/sync/advanced/client-id) 그룹·멤버 id 는 앱이 UUID v7 로 만들어 보내므로 재시도해도 중복이 생기지 않는다. 시각은 서버 `now()` 로 쓴다.

| 테이블 | 컬럼 | 제약 |
| --- | --- | --- |
| `profiles` | `id`(= 사용자 id), `display_name`, `updated_at`, `deleted_at` | `auth.users` 로의 외래 키는 **두지 않는다**(계정 삭제 뒤에도 4단계 정산 기록의 참조가 필요) |
| `groups` | `id`, `name`, `updated_at`, `deleted_at` | |
| `group_members` | `id`, `group_id`, `user_id`, `role`, `joined_at`, `updated_at`, `deleted_at` | `(group_id, user_id)` UNIQUE, `user_id → profiles.id`, 살아 있는 `owner` 는 그룹당 1명(부분 UNIQUE), `user_id` 인덱스 |
| `group_invites` | `id`, `group_id`, `code`, `expires_at`, `used_count`, `max_uses`, `revoked_at`, `created_at` | `code` UNIQUE. 동기화 대상 아님 |
| `private.invite_attempts` | `user_id`, `code`, `attempted_at` | 1시간 지난 행은 다음 호출 때 정리. 동기화 대상 아님 |

이름 길이는 앱이 grapheme 으로 세고, 서버는 숨은 문자와 공백을 정리한 뒤 1~200 코드포인트이고 보이는 글자가 있는지 검사한다(앱의 `core/text/visible_text.dart` 와 같은 규칙). 이모지 하나가 여러 코드포인트라 서버가 더 느슨해야 한다. 그룹 이름은 `cleanVisibleText` 를 거쳐 1~30자다. 가족 이모지(7 코드포인트)는 30개면 210 이라 서버가 거부하므로, `cleanVisibleText` 에 200 코드포인트 상한을 넣어 앱에서 먼저 막는다(표시 이름에도 적용).

| 대상 | anon | authenticated 읽기 | authenticated 쓰기 |
| --- | --- | --- | --- |
| `profiles` | 거부 | 나, 그리고 지금 같은 그룹에 있는 사람 | 거부(RPC 만) |
| `groups` | 거부 | 내가 속한, 삭제되지 않은 그룹 | 거부(RPC 만) |
| `group_members` | 거부 | 내가 속한 그룹의 행 | 거부(RPC 만) |
| `group_invites`, `private.*` | 거부 | 거부 | 거부 |

| RPC | 권한 | 동작 |
| --- | --- | --- |
| `save_profile(name)` | 본인 | 생성 또는 변경. 삭제된 계정은 거부 |
| `create_group(group_id, member_id, name)` | 로그인 | 그룹과 소유자 행 생성. 같은 id 를 본인이 다시 보내면 성공으로 응답. 1인당 그룹 10개 |
| `rename_group`, `delete_group` | 소유자 | 삭제는 그룹·멤버 soft delete, 초대 취소 |
| `get_or_create_invite(group_id, renew)`, `revoke_invite` | 소유자 | 유효 코드 1개 유지 |
| `register_invite_attempt(code)` | 로그인 | 확인할 코드를 기록하면 `true`, 1시간 10건을 넘으면 `false` |
| `accept_invite(member_id, code)` | 로그인 | `joined` / `already_member` / `invalid` / `group_full` / `limit_reached`. 기록되지 않은 코드는 `attempt_required`. 초대·그룹 행을 잠가 동시 참여에도 횟수와 정원을 지킨다. 이미 구성원이면 횟수를 쓰지 않고, 나갔던 사람은 기존 행을 되살려 `member` 로 둔다 |
| `leave_group` | 구성원 | 소유자는 혼자일 때만 가능하고 그룹도 삭제된다. 다른 사람이 있으면 먼저 소유권을 넘긴다 |
| `remove_member` | 소유자 | 자신은 불가. 초대 자동 취소 |
| `transfer_ownership` | 소유자 | 한 트랜잭션에서 역할 교환 |
| `delete_account()` | 본인 | 아래 |

없는 그룹과 권한 없는 그룹은 모두 `not_allowed` 로 응답해 존재 여부를 알리지 않는다.

**계정 삭제**(한 트랜잭션): 소유한 그룹은 가장 먼저 참여한 구성원에게 넘기고, 혼자인 그룹은 이름을 "삭제된 그룹" 으로 바꾸고(이름은 1자 이상이어야 하므로 비우지 않는다) soft delete → 내 멤버십 soft delete → `display_name` 을 "탈퇴한 구성원" 으로 바꿈 → 초대 시도 기록 삭제 → `auth.users` 행 삭제. 삭제 뒤에도 발급된 JWT 는 만료까지 유효하므로 [User data](https://supabase.com/docs/guides/auth/managing-user-data) `require_user()` 는 `auth.users` 에 행이 있는지 확인하고, 멤버십이 없으니 RLS 로도 그룹을 읽을 수 없다(이름이 지워진 자기 프로필 행만 보인다). RPC 에서 `auth.users` 를 지울 수 있음은 T1 에서 확인했다.

**3단계 PowerSync 적합성**: publication 이름은 `powersync` 여야 하고 테이블을 지정할 수 있다. [연동 문서](https://docs.powersync.com/integration-guides/supabase-+-powersync) `profiles`·`groups`·`group_members` 만 넣고 초대는 뺀다. PowerSync 는 별도 복제 역할로 읽으므로 **RLS 가 적용되지 않는다고 보고** 같은 멤버십 조건을 Sync Streams 에 다시 쓴다. 필요한 `IN (SELECT ...)`, `INNER JOIN`, `IS NULL` 은 지원된다. [Queries](https://docs.powersync.com/sync/streams/queries), [Supported SQL](https://docs.powersync.com/sync/supported-sql) 스트림의 실제 실행은 3단계에서 확인한다.

### 로컬 스키마·동기화 규칙 변경

모두 localOnly 이고 업로드 큐에 쌓이지 않는다. 컬럼은 PowerSync 규칙에 따라 `id` 외 nullable, 필수값은 조회 조건으로 거른다. 기존 `local_shopping_items` 는 바꾸지 않는다.

- `cache_profiles`: `id`(사용자), `display_name`
- `cache_groups`: `id`, `account_id`, `name`
- `cache_group_members`: `id`, `account_id`, `group_id`, `user_id`, `display_name`, `role`

캐시는 서버의 사본이라 교체할 때 물리 삭제한다. 하드 삭제 금지는 동기화 대상 테이블의 규칙이므로 어긋나지 않는다. 서버에서 삭제된 행은 받지 않아 `deletedAt` 도 두지 않는다. 충돌 정책 변경은 없다(서버 판정).

### 패키지·도구

| 구분 | 이름 | 버전 | 비고 |
| --- | --- | --- | --- |
| dependencies | supabase_flutter | 2.18.5 | 3.0.0 은 dev 단계라 쓰지 않는다. [pub.dev](https://pub.dev/packages/supabase_flutter) |
| dependencies | flutter_secure_storage | 11.2.0 | Android 6.0 이상. iOS 최소 버전은 미확인(T1). [pub.dev](https://pub.dev/packages/flutter_secure_storage) |
| 개발 도구, CI | Supabase CLI | 설치 시 버전 고정 | `brew install supabase/tap/supabase`, Docker 엔진 필요. [CLI](https://supabase.com/docs/guides/local-development/cli/getting-started) CI 는 `supabase/setup-cli@v3`, 비밀값 불필요. [setup-cli](https://github.com/supabase/setup-cli) |

`supabase test db` 는 컨테이너에서 pgTAP 을 실행하므로 `psql` 설치는 필요 없다. [CLI 문서](https://supabase.com/docs/reference/cli/supabase-test-db) 초대 코드는 Flutter 기본 `Clipboard` 로 복사한다.

### 환경과 키

- **로컬(Docker)**: 개발, 모든 자동 테스트, CI. 메일은 Mailpit 에서 확인. **개발(Supabase Free)**: 실제 메일과 휴대폰 확인. **운영**: 6단계에서 별도 프로젝트로 생성.
- 설정 파일은 `dart_defines.local.json`, `dart_defines.dev.json` 이고 커밋하지 않는다. `.gitignore` 의 `dart_defines*.json` 은 예시 파일도 막으므로 키 이름은 README 에 적는다.
- Free 는 활성 프로젝트 2개, 1주 비활성 시 일시정지, 자동 백업 없음. [가격](https://supabase.com/pricing)
- 앱에는 `SUPABASE_URL` 과 `SUPABASE_PUBLISHABLE_KEY` 만 넣는다. publishable key 는 공개돼도 되지만 RLS 가 유일한 방어선이 된다. secret key 는 RLS 를 우회하므로 앱·저장소·CI 어디에도 두지 않는다. 기존 `anon`/`service_role` 키는 2027년 초 폐기 예정이라 쓰지 않는다. [API keys](https://supabase.com/docs/guides/getting-started/api-keys)
- 스키마는 마이그레이션 파일로만 바꾼다. 개발 프로젝트에는 사용자 승인 후 `supabase db push --remote` 로 수동 배포한다. CLI v3 는 `--remote` 가 없으면 **로컬**에 적용하고, 원격 변경은 확인을 묻는다. [v3 안내](https://supabase.com/docs/guides/local-development/cli/migrating-to-v3) `supabase config push` 는 쓰지 않는다. 로컬용 값(요청 한도 1000, localhost 주소)이 실제 프로젝트에 올라간다. 공개 저장소이므로 배포용 비밀값을 CI 에 넣지 않는다.

### 화면

장보기가 첫 화면인 것은 그대로다. 앱바의 계정 아이콘을 **그룹 아이콘 하나로 바꾸고** 계정은 그룹 목록 앱바로 옮긴다. 하단 탭은 가계부가 생기는 4단계에 넣는다.

```
장보기 ─[그룹 아이콘]─ /groups (SignedInGate)
          ├ 로그아웃 → 이메일 → 코드 6자리 ┐
          ├ 이름 없음 → 이름 입력 ─────────┤ 같은 경로에서 상태에 따라 바뀜(2a 방식)
          └ 준비됨 → 그룹 목록 ←───────────┘
그룹 목록 ─ [만들기 시트] [코드로 참여 시트] [계정 /groups/account] → 상세 /groups/:groupId (이것도 SignedInGate)
그룹 상세 ─ 구성원 목록, 이름
   소유자: 초대 코드(보기·복사·재발급·취소), 이름 변경, 구성원별 내보내기·소유권 넘기기, 그룹 삭제
   구성원: 나가기
```

`/groups/account` 는 `/groups/:groupId` 보다 먼저 선언한다. 소유자에게는 나가기 대신 "나가려면 먼저 소유권을 넘겨 주세요" 를 보인다(혼자면 그룹 삭제와 같다). 그룹이 여러 개여도 "현재 그룹" 개념은 두지 않는다(3단계).

| 상태 | 화면 |
| --- | --- |
| 서버 설정 없음 / 인증 오류 | "이 빌드에는 서버 설정이 없어요" / 오류와 다시 시도. 장보기는 정상 |
| 캐시 없음 + 갱신 중 / 갱신 실패 | 진행 표시 / "그룹 정보를 아직 받지 못했어요" 와 다시 시도. **"그룹 없음" 으로 보이지 않게 한다** |
| 캐시 없음 + 갱신 완료 | "아직 그룹이 없어요" 와 만들기·참여 버튼 |
| 캐시 있음 + 오프라인 / 그 밖의 실패 | 목록 위에 "오프라인이에요. 마지막으로 받은 정보예요" / "새로 받지 못했어요. 마지막으로 받은 정보예요". 변경 버튼은 막지 않고 누르면 오류로 알린다 |
| 상세를 보는 중 그룹이 사라짐(내보내짐, 삭제됨, 계정 전환) | 제자리에 "이 그룹을 볼 수 없어요. 나갔거나 삭제된 그룹이에요" 와 목록으로 버튼 |
| 변경 실패 | 입력칸 아래나 확인 창 안에 이유 1개. 입력값 유지. 요청마다 10초 시간 초과 |
| 변경 성공, 갱신 실패 | 실패로 표시하지 않고 목록에서 "변경됐어요. 목록은 연결되면 갱신돼요". 만들기·참여 뒤에도 상세로 가지 않는다(캐시에 아직 없음) |
| 되돌릴 수 없는 동작 | 재발급·코드 취소·내보내기·넘기기·나가기·삭제는 확인 창. 창 안에서 실행하고 실패도 창 안에 보인다. 나가기·삭제 뒤 이동은 사라지지 않는 상세 화면 State 가 맡는다 |

**장보기가 아직 공유되지 않는다는 안내**: 그룹 목록(빈 상태 포함)과 상세 위쪽, 참여 시트에 항상 보인다. "장보기 목록은 아직 그룹과 공유되지 않아요. 지금은 이 휴대폰에만 저장돼요." 시기는 약속하지 않는다. 장보기 화면은 바꾸지 않는다.

**초대 코드**: 소유자가 "초대 코드 보기" 를 눌러야 요청한다(유효한 코드가 없으면 새로 만들어진다). `ABCD-EFGH`, 만료 날짜, 남은 인원을 보인다. 복사는 표시된 코드만 넣고 버튼 옆에 "복사했어요" 를 보인다. 구성원을 내보내거나 코드를 취소하면 화면에서도 지운다.

**참여 흐름**: 저장소가 사용자 id 와 마지막으로 보낸 코드를 메모리에 기억한다. **같은 코드를 다시 보내면 `accept_invite` 부터** 보내 횟수를 아끼고, 다른 코드면 `register_invite_attempt` 부터 보낸다. 한 번 누를 때 요청은 최대 3개다.

| 상황 | 앱 동작 | 문구·결과 |
| --- | --- | --- |
| 형식이 틀림(8자 아님, `U` 등) | 요청 0 | "코드 8자리를 확인해 주세요" |
| 처음 보내는 코드 | 기록 → `true` 면 수락 | |
| 기록이 `false` | 수락을 보내지 않음 | `rateLimited`: "코드는 1시간에 10번까지 확인할 수 있어요. 나중에 다시 시도해 주세요" |
| `joined`, `already_member` | 갱신하고 시트를 닫은 뒤 상세로 이동. 둘을 구분하지 않는다(유실 뒤 재시도면 `already_member` 가 정상) | 성공 |
| `invalid` | 시트 유지. 같은 코드의 재시도는 기록이 남아 있어 횟수를 쓰지 않는다 | `invalidInvite`: "코드가 틀렸거나 만료됐어요" |
| `group_full` / `limit_reached` | 시트 유지. 서버가 기록을 지웠으므로 재시도는 `attempt_required` 를 거쳐 기록부터 다시 한다 | "그룹 인원이 가득 찼어요" / "그룹은 10개까지 참여할 수 있어요" |
| 재시도의 수락이 `attempt_required` | 기록 → 수락을 한 번만 더 한다. 또 오면 `unknown` | 사용자에게 보이지 않음 |
| `not_allowed`, 모르는 응답 | 멈춤. 다음 시도에는 새 `member_id` | `unknown` |
| 기록이나 수락의 응답을 못 받음 | 자동 재시도 없이 멈춤. 사용자가 다시 누르면 위 "같은 코드" 규칙. 이미 참여했으면 `attempt_required` → 기록 → `already_member` | `offline`. `used_count` 는 1 |
| 처리 중 두 번 탭, 키보드 완료 | 두 번째는 무시 | 저장소 호출 1회 |
| 처리 중 시트를 닫거나 화면을 벗어남 | 요청은 끝까지 진행하고 성공하면 목록에 나타난다. 이동과 실패 안내는 하지 않는다. 다시 입력해도 안전하다 | |
| 요청 사이에 로그아웃·계정 전환 | 다음 요청 전에 시작할 때의 사용자 id 와 비교해 다르면 중단한다. 비교하지 않으면 **다른 계정이 참여**할 수 있다 | `signedOut` |

확인 창이 떠 있는 동안 세션이 끊기면 아래 화면만 로그인으로 바뀐다. 창에서 실행하면 이유를 보이고 닫을 수 있어야 한다. 갱신 상태 `done` 은 새 목록이 화면에 나간 뒤에 알린다(먼저 알리면 잠깐 "그룹 없음" 으로 보인다).

멤버십은 (그룹, 사용자)로 유일하므로 `member_id` 는 한 번 누를 때마다 새로 만들어도 중복되지 않는다.

1단계에서 배운 점: 오류는 **해당 입력칸이나 버튼 옆에** 표시하고 장보기의 실행 취소 SnackBar 를 지우지 않는다(QA D1). 그룹 화면은 SnackBar 를 쓰지 않는다. 로그에는 오류 종류만 남기고 이메일·코드·토큰·이름은 남기지 않는다.

접근성: 아이콘 버튼에는 tooltip("그룹", "계정", "엄마 관리"), 결과·오류 문구에는 `liveRegion`, 초대 코드는 한 글자씩 읽히는 라벨("초대 코드 A B C D E F G H"), 역할은 색이 아니라 글자("소유자", "나")로 보인다.

2b 의 테스트용 Key(2a 의 것은 유지하고 `shopping.openAccount` 만 제거): `shopping.openGroups`, `auth.gate`, `groups.screen`, `groups.openAccount`, `groups.create`, `groups.join`, `groups.notShared`, `groups.stale`, `groups.retry`, `groups.empty`, `groups.notice`, `groups.item.<id>`, `groupName.field`, `groupName.submit`, `join.code`, `join.submit`, `group.screen`, `group.gone`, `group.rename`, `group.leave`, `group.delete`, `group.member.<userId>`, `group.member.menu.<userId>`, `group.member.remove`, `group.member.makeOwner`, `group.invite.show`, `group.invite.code`, `group.invite.copy`, `group.invite.renew`, `group.invite.revoke`, `group.invite.error`, `confirm.submit`, `confirm.error`.

### 테스트 방식

- **pgTAP**: 트랜잭션 안에서 역할과 JWT claim 을 바꿔 정책·RPC 를 검사한다. [Testing](https://supabase.com/docs/guides/local-development/testing/overview)
- **`test_backend/`**: Mailpit 에서 코드를 읽어 실제로 로그인한 사용자 A·B·C 로 publishable key + HTTP 공격과 동시 요청을 보낸다. pgTAP 은 세션이 하나라 동시성을 볼 수 없다.
- **위젯·Repository**: Fake 저장소와 실제 로컬 SQLite. 네트워크를 쓰지 않는다.
- **iOS E2E**: 시뮬레이터 테스트는 앱을 제거해 **데이터를 지우므로** 전용 시뮬레이터를 만들어 쓰고, 파일을 하나씩 실행한다. 1단계처럼 DB 는 임시 경로를 쓴다.

## 스파이크 결과 (T1, 2026-12-22)

| 확인한 것 | 결과 |
| --- | --- |
| 로컬 스택(CLI 3.7.0, Docker) | 필요한 서비스만 켜서 동작. 켜기와 설정 파일 생성은 `tool/start_backend.sh` |
| RPC 에서 `auth.users` 삭제 | **된다.** Edge Function 불필요. 삭제 뒤 기존 토큰의 RPC 는 `not_authenticated`, refresh 는 거부 |
| Keychain | iPhone 17 시뮬레이터(iOS 27.3)에서 저장·재시작 뒤 복원·삭제 성공. 플러그인의 iOS 최소 버전은 13.0 |
| 비밀번호 가입으로 남의 주소 선점 | `enable_confirmations = true` 이면 확인 전 로그인 거부. 주인이 코드로 로그인하면 먼저 넣은 비밀번호는 무효. **개발·운영 프로젝트에서도 이 설정을 켜야 한다** |
| 만료 토큰 오프라인 시작, CI 에서 스택 기동 | 각각 AC20, AC26 에서 확인 |

구현하며 정한 것:

- 세션 삭제에 실패하면 설치 ID 를 새로 만들어 이전 세션을 쓸 수 없게 한다.
- 로그인은 PKCE 대신 implicit 흐름을 쓴다. 링크를 쓰지 않아 PKCE 가 지킬 대상이 없고, 쓰면 검증값이 `shared_preferences` 에 남는다.
- 2a 에는 그룹 화면이 없어 앱바에 계정 아이콘(`shopping.openAccount`)을 둔다. 2b(T9)에서 그룹 아이콘으로 바꾼다.
- 로그인·이름·계정은 한 경로(`/account`)에서 상태에 따라 바뀐다. 별도 화면 파일 대신 `presentation/widgets/` 의 폼으로 나눴다.
- 연결 끊김 오류를 구분하고 테스트에서 가짜 서버를 쓰려고 `http`(이미 간접 의존성)를 직접 의존성에 추가했다.

## 사용자가 직접 준비할 것

T8~T11 에는 필요 없다. P2~P4 는 AC27, P5 는 AC28 에 필요하다. **비밀번호, DB 비밀번호, secret key, SMTP 키는 대화나 파일로 전달하지 않는다.** 비밀번호 관리자에 두고 화면이나 터미널 프롬프트에 직접 입력한다. Apple Developer Program(연 99 USD)은 2단계에 필요 없다.

**P1. Supabase CLI·Docker** — 완료(2a).

**P2. Supabase 개발 프로젝트** ($0. Free 는 활성 프로젝트 2개, 1주 비활성 시 일시정지, 자동 백업 없음. [가격](https://supabase.com/pricing))

1. 새 프로젝트를 만든다. 지역은 나중에 바꿀 수 없고 서울(`ap-northeast-2`)을 고를 수 있다(Q12). [Regions](https://supabase.com/docs/guides/platform/regions)
2. **Integrations > Data API** 의 설정: `Exposed schemas` 는 `public` 하나만(`graphql_public` 이 있으면 뺀다), `Automatically expose new tables` 는 끈다. 마이그레이션을 배포하기 **전에** 한다. [Data API](https://supabase.com/docs/guides/api/securing-your-api), [Schemas](https://supabase.com/docs/guides/api/using-custom-schemas)
3. **Database > Extensions** 에서 `pg_graphql` 이 꺼져 있는지 본다. 새 프로젝트는 자동으로 켜지 않는다고 공지됐지만 실제 적용일은 미확인이라 눈으로 확인하고, 켜져 있으면 끈다. [공지](https://supabase.com/changelog/42180-breaking-change-pg-graphql-no-longer-enabled-automatically-within-approx-3-weeks-from-today), [pg_graphql](https://supabase.com/docs/guides/database/extensions/pg_graphql)
4. **Authentication > Sign In / Providers**: 가입 허용 켬, 익명 로그인·수동 연결 끔. **Email** 에서 `Confirm email` 켬, `Email OTP expiration` 600초, 코드 길이 6(길이 항목의 화면 이름은 미확인). [설정](https://supabase.com/docs/guides/auth/general-configuration), [OTP](https://supabase.com/docs/guides/auth/auth-email-passwordless)
5. **Settings > API Keys**(또는 `Connect`)에서 프로젝트 URL 과 publishable key 를 복사해 저장소 루트의 `dart_defines.dev.json` 을 직접 만든다. 키 이름은 README 와 같다. secret key 는 복사하지 않는다. [API keys](https://supabase.com/docs/guides/getting-started/api-keys)

**P3. 도메인** — 등록 업체에서 구입한다(연 단위 유료, 금액 미확인). DNS 레코드를 직접 고칠 수 있어야 한다.

**P4. Resend 와 메일** ($0. 하루 100통, 월 3,000통, 도메인 3개. [가격](https://resend.com/pricing))

1. Resend **Domains > Add Domain** 에 `auth.<내 도메인>` 같은 하위 도메인을 넣고, `Records` 의 DKIM·SPF 레코드를 도메인 업체의 DNS 에 그대로 옮긴다. 보통 15분, 길면 72시간 걸린다. 인증 뒤 DMARC 도 추가한다. [도메인 추가](https://resend.com/docs/dashboard/domains/add-domain)
2. Resend 에서 API key 를 만든다(보내기 전용 권한을 고를 수 있는지는 미확인).
3. Supabase **Authentication > Notifications > Email > SMTP Settings** 에 보내는 주소(`no-reply@auth.<내 도메인>`)와 이름, host `smtp.resend.com`, port `465`, username `resend`, password 에 API key 를 넣고 저장한다. [Resend SMTP](https://resend.com/docs/send-with-supabase-smtp)
4. **그다음** Email Templates 의 `Confirm sign up` 과 `Magic link or OTP` **둘 다** 제목을 "Nest 로그인 코드", 본문을 `supabase/templates/code.html` 의 내용으로 바꾼다. 새 Free 프로젝트는 3번을 하기 전에는 템플릿을 고칠 수 없고, 하나만 바꾸면 신규나 기존 사용자 중 한쪽에 링크가 간다. [템플릿](https://supabase.com/docs/guides/auth/auth-email-templates)
5. **Authentication > Rate Limits** 에서 메일 한도가 시간당 30 이상인지 본다(기본 메일은 2). [변경](https://supabase.com/docs/guides/auth/rate-limits/change)

**배포** (T12, 사용자가 터미널에서): `supabase login` → `supabase link <프로젝트 ref>` → `supabase db push --remote --dry-run` 으로 마이그레이션 5개를 확인 → `supabase db push --remote` 에서 승인.

**P5. Android SDK** ($0, [Flutter 문서](https://docs.flutter.dev/platform-integration/android/setup)): Android Studio 설치 → SDK Manager 에서 API 36 과 Build-Tools, Command-line Tools, Emulator, Platform-Tools, CMake, NDK 설치 → `flutter doctor --android-licenses` → Device Manager 에서 ARM 이미지 에뮬레이터 생성 → `flutter doctor` 의 Android 항목에 오류가 없는지 확인. 용량은 미확인.

## 작업 분할

예상은 stage-1 과 같은 기준의 작업 크기이며 실측이 아니다. T1~T7 은 완료됐다(2a). T8 부터는 한 행이 커밋 하나이고, 커밋마다 `flutter analyze` 와 `flutter test` 가 통과해야 한다.

| ID | 작업 | 산출물 | 예상 |
| --- | --- | --- | --- |
| T1 | 스파이크: 로컬 스택 기동, 앱에서 코드 로그인, Keychain 저장(시뮬레이터 권한 포함), 만료 토큰 오프라인 시작, RPC 의 `auth.users` 삭제, CI 에서 스택 기동 | 결과를 이 문서에 기록 (architect) | 4h |
| T2 | 테이블, 인덱스, grant, RLS, `private` 함수와 pgTAP | `supabase/migrations`, `tests` | 4h |
| T3 | 프로필·그룹·구성원 RPC 와 pgTAP | 위와 같음 | 4h |
| T4 | 초대 RPC, 계정 삭제 RPC 와 pgTAP | 위와 같음 | 4h |
| T5 | HTTP 침투·동시성 테스트, CI 의 별도 job | `test_backend/`, `ci.yml` | 4h |
| T6 | 서버 설정, 클라이언트, 보안 저장소, auth domain·data 와 테스트, import 규칙 | `core/backend`, `features/auth/{domain,data}` | 4h |
| T7 | 로그인·이름·계정 화면과 위젯 테스트 → **PR 2a** | `features/auth/presentation` | 4h |
| T8a | 공용 부분 정리(오프라인 오류 표시 외에 화면 동작 변화 없음): `AuthForm` → `SingleFieldForm`(제출 Key 를 인자로), `isOfflineError` 분리, 이름 200 코드포인트 상한, `SignedInGate` 추출. `refreshProfile` 의 조회에도 `retry(enabled: false)` 를 붙여 오프라인 오류를 바로 보인다 | `core/{widgets,backend,text}`, `features/auth`, `test/core/text/`(신규) | 3h |
| T8b | 그룹 domain, 캐시 테이블 2개, `clearServerCache` 를 auth 저장소에 연결, 조회·갱신(격리, 늦은 응답, 번호)과 테스트 | `features/groups/{domain,data}`, `core/db` | 4h |
| T8c | 변경 명령, 오류 분류, 참여 흐름과 테스트. 앱 저장소를 실제 서버에 붙인 테스트 | `features/groups/data`, `test_backend/group_repository_test.dart` | 4h |
| T9 | 경로와 앱바 아이콘 교체, 그룹 목록·만들기·참여 시트, `FakeGroupRepository` 와 위젯 테스트. 2a 테스트의 `shopping.openAccount` 경로 수정 | `features/groups/presentation`, `core/router` | 4h |
| T10a | 그룹 상세: 구성원, 이름 변경, 내보내기, 넘기기, 나가기, 삭제와 위젯 테스트 | 위와 같음 | 4h |
| T10b | 초대 카드(보기·복사·재발급·취소), 접근성·큰 글자 검사 | 위와 같음 | 2h |
| T11 | iOS E2E, 기존 E2E 경로 수정과 회귀, 오프라인 E2E 에 그룹 캐시 추가, README → **PR 2b** | `integration_test/group_flow_test.dart` | 4h |
| T12a | Android 설정: main manifest 의 INTERNET 권한, 백업에서 세션 제외(`dataExtractionRules`, `fullBackupContent`) → AC28 | `android/app/src/main` | 2h |
| T12b | 개발 프로젝트 점검 도구, 배포, 실제 메일 확인 → AC27 | `tool/check_dev_project.dart` | 3h |

T12a: INTERNET 권한은 지금 debug·profile 에만 있어 release 빌드는 서버에 닿지 못한다. 보안 저장소는 SharedPreferences 에 암호문을 두므로 `sharedpref` 전체와 `install_id` 파일을 클라우드 백업·기기 간 이전에서 모두 뺀다. `allowBackup="false"` 는 장보기 백업까지 없애고 일부 기기의 기기 간 이전은 막지 못해 쓰지 않는다. [Auto Backup](https://developer.android.com/identity/data/autobackup)

T12b: 지금의 `test_backend` 는 로컬 주소가 아니면 실행을 거부하고 Mailpit 에서 코드를 읽으므로 개발 프로젝트에는 쓸 수 없다. 이 안전장치는 그대로 두고 별도 도구를 만든다. 도구는 publishable key 만 쓰고 이메일과 코드는 사용자가 터미널에 직접 입력하며, 화면에 토큰·이메일을 출력하지 않고 끝나면 만든 계정 2개를 `delete_account` 로 지운다.

## 완료 기준 (AC)

"로컬 스택" 은 `supabase start` 상태, A 는 소유자, B 는 구성원, C 는 외부인이다. `<defs>` 는 `--dart-define-from-file=dart_defines.local.json`.

상태([2a QA](../qa/stage-2-report.md)): **2a 에서 통과** AC1~AC18, AC21, AC25. AC20 은 그룹 캐시만 남음. AC26 은 QA 뒤에 확인해 통과(PR 과 병합 후 `main` 모두 두 job success). **2b 에서 통과** AC19, AC20(나머지), AC22~AC24, AC29~AC33 과 다시 실행한 AC1~AC4, AC25. AC26 은 PR 의 CI 로 확인. **T12** AC27, AC28. 서버를 바꾸지 않으므로 AC5~AC17 은 CI 의 재실행, AC18 은 AC24 의 `auth_flow`·`qa_reinstall` 실행으로 갈음한다.

| ID | 기준 | 검증 방법(명령·입력) | 기대 결과(수치) |
| --- | --- | --- | --- |
| AC1 | 정적 분석·포맷 | `flutter analyze`, `dart format --output=none --set-exit-if-changed lib test test_backend integration_test` | 둘 다 exit 0, 문제 0건 |
| AC2 | 전체 테스트, 1단계 회귀 | `flutter test` (서버 없이) | exit 0, 실패 0, 건너뜀 0 |
| AC3 | 마이그레이션 재현성 | `supabase db reset` 2회, `supabase db diff` | 모두 exit 0, 차이 0 |
| AC4 | 서버 규칙 | `supabase test db` | exit 0, 실패 0 |
| AC5 | 외부인 읽기 침투 | HTTP: C 가 A 의 그룹 id 를 알고 `groups`, `group_members`, `profiles` 를 조회. 중첩 조회도 시도 | A·B 와 그 그룹의 행 0(C 자신의 프로필만 보임). 같은 요청을 B 가 하면 1행 이상 |
| AC6 | 직접 쓰기 침투 | HTTP: B 와 C 가 네 테이블에 각각 INSERT·UPDATE·DELETE(24회). 자신을 `owner` 로 바꾸기, C 를 멤버로 넣기 포함 | 24회 모두 거부, 데이터 변화 0 |
| AC7 | 비로그인 침투 | HTTP: publishable key 만으로 네 테이블 조회와 모든 RPC 호출 | 모두 거부, 반환 0행 |
| AC8 | 함수 권한 | pgTAP: `public`·`private` 의 definer 함수 목록, `search_path`, `anon` 의 execute, RLS 켜짐 여부 | 허용 목록과 차이 0, `search_path` 미지정 0, anon 허용 0, RLS 꺼진 테이블 0 |
| AC9 | 소유자 전용 RPC | B 와 C 가 이름 변경, 삭제, 초대 발급·취소, 내보내기, 넘기기 호출(12회) | 12회 모두 `not_allowed`, 없는 그룹 id 의 응답과 같음 |
| AC10 | 초대 수명 | 만료, 취소, 재발급 전 코드, 11번째 사용, 없는 코드 | 5회 모두 `invalid`, 구성원 증가 0 |
| AC11 | 추측 제한 | 한 계정이 틀린 코드 10회 후 올바른 코드 입력. 시도 시각을 61분 전으로 바꾸고 재시도. 다른 계정은 틀린 코드 30개를 동시에 전송. 결과에 따라 오류가 나는 필터를 붙여 반복, 1번 요청을 생략하거나 되돌린 뒤 2번 호출 | 11번째 기록 거부, 이후 `joined`. 동시 전송은 확인 10, 거부 20. 필터를 붙여도 10건까지만 확인되고 참여 0. 생략·되돌리기는 맞는 코드와 틀린 코드의 응답이 같음 |
| AC12 | 동시 참여 | 남은 횟수가 1인 코드로 5명이 동시에 참여. 정원이 1 남은 그룹도 반복 | 각각 `joined` 1, 나머지 4 거부 |
| AC13 | 재시도 안전 | 같은 id 로 `create_group` 2회, 같은 사용자가 `accept_invite` 2회 | 그룹 1, 소유자 1, `used_count` 1 |
| AC14 | 내보내기·탈퇴 | A 가 B 를 내보낸 뒤 B 가 기존 토큰으로 조회, 기존 코드로 참여 | 조회 0행, `invalid`. 원본 멤버 행은 `deleted_at` 과 함께 1행 |
| AC15 | 소유자 불변식 | 구성원이 있는 소유자의 탈퇴, 넘기기 후 탈퇴, 혼자인 소유자의 탈퇴 | 거부 / 성공 / 성공하고 그룹 삭제. 살아 있는 그룹의 소유자는 항상 1명 |
| AC16 | 계정 삭제 | B 가 있는 그룹의 A 가 삭제. A 의 기존 토큰으로 조회와 `save_profile` | B 가 소유자, `auth.users` 에 A 0행, A 의 이름 0건, 그룹·구성원 조회 0행, RPC 거부. 같은 이메일로 다시 가입하면 새 id |
| AC17 | 로그인 | HTTP: Mailpit 메일로 로그인, 틀린 코드, 재사용, 60초 안 재요청 | 메일에 6자리 코드 1개와 링크 0개, 성공 1, 나머지 3회 거부 |
| AC18 | 세션 저장 위치 | 시뮬레이터에서 로그인 후 앱 컨테이너 파일에서 refresh token 검색. 앱 삭제 후 재설치 | 0건. 재설치 후 로그아웃 상태 |
| AC19 | 캐시 격리 | `flutter test test/features/groups/data test/features/auth/data`: ① A 로 갱신 → **그룹 저장소를 만들지 않고** auth 저장소로 로그아웃 ② 서버의 세션 거부 ③ A 의 응답을 C 로그인 뒤에 도착시킴 ④ 지우기를 건너뛴 A 의 행이 남은 채 C 로 조회·갱신 | ①② `cache_*` 3개 테이블 0행 ③ 늦은 응답으로 쓴 행 0 ④ C 에게 A 의 그룹 0건, 갱신 뒤 A 의 행 0. 모두 `local_shopping_items` 변화 0 |
| AC20 | 만료 토큰 오프라인 시작 | `flutter test integration_test/qa_offline_session_test.dart -d <ID> <defs>`: 만료시킨 세션과 닿지 않는 주소로 앱을 다시 연 뒤 원래 주소로 연다(2a QA 의 방법) | 장보기 추가 성공, 로그인 유지, 그룹 1개와 `groups.stale` 1개 표시, 원래 주소에서 `groups.stale` 0개 |
| AC21 | 인증 장애 격리 | 위젯 테스트: 서버 설정 없음, 보안 저장소 예외, 응답 없음 | 세 경우 모두 `shopping.screen` 1개, 추가 성공, 예외 0 |
| AC22 | 실패 UI | `flutter test test/features/groups/presentation`: 변경 10종(만들기, 참여, 이름 변경, 코드 보기·재발급·취소, 내보내기, 넘기기, 나가기, 삭제)에 `offline`·`notAllowed` 를 각각 주입(20건). 처리 중 두 번 탭(10건). 실행 취소 SnackBar 가 뜬 채 만들기 실패. 변경은 성공하고 갱신만 실패 | 20건 모두 이유 1개 표시, 입력이 있는 3종은 값 유지. 두 번 탭은 저장소 호출 1회. "실행 취소" 1개 유지. 갱신만 실패하면 오류 0, `groups.notice` 1 |
| AC23 | 입력 검증 | `flutter test test/features/groups/domain test/core/text`: 그룹 이름(공백, 30자, 31자, 이모지 30개, 가족 이모지 30개=210 코드포인트, 숨은 문자만), 코드 `abcd-efgh`, `ABCD EFGH`, `OIL0-1234`, 7자, 9자, `U` 포함. 틀린 형식은 참여 시트에서도 제출 | 이름: 거부, 허용, 거부, 허용, 거부, 거부 / 코드: 앞의 둘은 같은 값, `01101234`, 거부 3. 시트에서 저장소 호출 0 |
| AC24 | iOS E2E | 전용 시뮬레이터에서 `flutter test integration_test/group_flow_test.dart -d <ID> <defs>`: 장보기 1개 추가 → A 로그인 → 그룹 생성 → 코드 보기 → 로그아웃 → B 로그인 → 소문자로 코드 입력해 참여. `app_smoke`, `shopping_flow`, `auth_flow`, `qa_offline_session` 도 파일별 실행하고 `qa_reinstall` 은 seed·check 순서로 실행 | 7회 실행 모두 exit 0. 상세에 구성원 2명, B 에게 그룹 1개, 로그아웃 직후 `cache_*` 0행, 장보기 1개 유지 |
| AC25 | 비밀값·계층 | `git grep -nE "sb_secret_[A-Za-z0-9]|eyJ[A-Za-z0-9_-]{20,}"`, `git ls-files 'dart_defines*' '*.env' 'supabase/.temp'`, `import_rules_test.dart`, 생성 파일을 뺀 `lib` 의 `wc -l` | 0건, 0개, 위반 0, 모두 250줄 이하 |
| AC26 | CI | PR 의 GitHub Actions: 기존 job + 서버 job(`supabase test db`, `flutter test test_backend <defs>`) | 두 job 모두 success, 저장소 비밀값 사용 0 |
| AC27 | 실제 메일과 개발 프로젝트 (**조건부**: P2~P4) | ① `supabase db diff --remote` ② `dart run tool/check_dev_project.dart dart_defines.dev.json` 에 팀원이 아닌 주소 2개(A, C)와 받은 코드를 입력. 도구는 비로그인 조회 5·RPC 13, C 의 A 그룹 조회(AC5 의 6개 쿼리), C 의 직접 쓰기 15 와 `apply_shopping_changes` 로 A 의 그룹을 노린 쓰기 3(횟수는 3단계의 테이블과 RPC 포함), `Accept-Profile: graphql_public` 조회, `/graphql/v1` 호출을 한다 ③ iPhone 이나 시뮬레이터에서 `dart_defines.dev.json` 으로 로그인 | ① 차이 0 ② 메일 3통에 코드 1개·링크 0개(A 에게 기존 사용자용 메일을 한 번 더 보내 두 템플릿을 모두 확인), 비로그인 18회와 C 의 쓰기 18회 모두 거부, C 에게 A 의 행 0(A 자신은 1행 이상), `graphql_public` 과 GraphQL 거부(여러 RPC 를 한 트랜잭션에 묶으면 참여를 둘로 나눈 의미가 없어진다), 끝난 뒤 계정 2개 삭제 ③ 로그인 성공. **3c 병합 전 필수** |
| AC28 | Android (**조건부**: P5) | `adb reverse tcp:54321 tcp:54321` 과 `adb reverse tcp:54324 tcp:54324` 로 로컬 스택을 연결([문서](https://developer.android.com/develop/ui/views/layout/webapps/access-local-server))하고 에뮬레이터에서 `app_smoke`, `shopping_flow`, `auth_flow`, `group_flow` 를 파일별 실행. `flutter build apk --release` 뒤 합쳐진 manifest 확인 | 4개 모두 exit 0. release 에 INTERNET 권한 1, 백업 규칙 2종 지정. SDK 가 없으면 통과가 아니라 **미검증**으로 표시 |
| AC29 | 참여 흐름 | `flutter test test/features/groups/data`(가짜 서버, 요청 순서 기록): "참여 흐름" 표의 응답별 경우. 기록 응답 유실 뒤 재시도, 수락 응답 유실 뒤 재시도, `invalid` 뒤 같은 코드, 기록과 수락 사이의 계정 전환 포함 | 요청 순서와 결과가 표와 같음. 기록 `false` 뒤 수락 0회, 한 번에 최대 3회, 같은 코드 재시도의 첫 요청은 수락, 계정 전환 뒤 추가 요청 0회 |
| AC30 | 갱신 순서 | 같은 폴더: 갱신 1 을 붙잡은 채 이름 변경 → 갱신 2 완료 → 갱신 1 도착. 갱신 2 가 실패하고 갱신 1 이 도착하는 경우 | 첫 경우 새 이름 유지, 갱신 1 로 쓴 행 0. 둘째 경우 갱신 1 의 결과가 저장됨 |
| AC31 | 화면 상태와 접근성 | `flutter test test/features/groups/presentation`: "상태" 표의 각 행, 로그아웃·이름 없음, 그룹 2개, 글자 크기 2배(320x568). 목록·상세·시트 2개에 `labeledTapTargetGuideline`, `androidTapTargetGuideline` 적용 | 상태별 지정 문구 1개, 갱신 전에 `groups.empty` 0개, 그룹 2개면 항목 2개, `groups.notShared` 는 목록·빈 상태·상세·참여 시트에 1개씩, 넘침 0, 지침 위반 0 |
| AC32 | 앱 구현과 실제 서버 | `flutter test test_backend/group_repository_test.dart <defs>`: 앱의 저장소로 생성 → 초대 → 참여 → 이름 변경 → 넘기기 → 나가기 → 삭제. 수락 요청은 서버에 전달하고 응답만 버린 뒤 재시도 | exit 0. 재시도 결과 성공, 구성원 2명, 남은 초대 9명. 나간 뒤 그 사용자의 캐시 0건 |
| AC33 | 만들기 재시도 | AC29 의 폴더와 만들기 시트: 응답 유실 뒤 같은 이름으로, 고친 이름으로 다시 제출 | 두 요청의 `group_id`·`member_id` 가 같음. 고친 경우에만 `rename_group` 1회 |

## 리스크·안전

| 리스크 | 영향 | 대응 |
| --- | --- | --- |
| RLS·RPC 실수(definer RPC 의 사용자 확인 누락 포함) | **다른 가족의 데이터 노출** | 쓰기는 RPC 만, 거부가 기본, AC5~AC9·AC14 를 CI 에서 매번 실행, reviewer 필수 확인 |
| 도메인 준비 지연, 메일 스팸 처리·한도 초과, Free 프로젝트 일시정지 | 로그인·그룹 변경 불가 | 장보기는 영향 없음. 개발은 로컬 스택으로 계속하고 AC27 만 보류, 일시정지는 수동 재개 |
| Keychain 이 서명·시뮬레이터 설정에 따라 실패, Android 백업에서 복원한 세션을 읽지 못함 | 로그인 유지 불가 | T1 에서 확인, 백업에서 세션 제외, 읽기 실패 시 로그아웃 처리, AC21 로 장보기 격리 |
| 개발 서버에 파괴적 명령(`db reset --remote`, `test db --remote`) | 데이터 삭제 | 로컬에서만 실행. 원격 `db push` 는 매번 사용자 승인. T12b 도구는 자기가 만든 계정만 지운다 |
| 사용자가 그룹에 들어가면 장보기가 공유된다고 생각함 | 가족이 목록을 못 보고 장을 봄 | 그룹 화면에 항상 안내(AC31). 3단계 전에는 외부에 배포하지 않는다 |
| 캐시의 구성원 이름이 Android 백업에 포함됨(장보기와 같은 DB 파일) | 다른 사람의 이름이 사용자의 백업에 남음 | 세션은 백업에서 빠지므로 복원 뒤 로그아웃 상태로 시작하고, 이때 `cache_*` 를 비운다 |
| 로그인이 메일 코드뿐이라 심사용 계정을 주기 어려움 | 심사 지연 | 6단계에서 심사용 로그인 방법 설계 |

## 확정된 질문 (2b, 추천안으로 확정)

| # | 질문 | 선택지 | 추천 |
| --- | --- | --- | --- |
| Q11 | 준비물(P2~P5)이 없을 때 PR 2b 를 어떻게 할까 | **A.** T8~T11 로 PR 2b 를 병합하고 T12 는 준비된 뒤 작은 PR 로 분리. AC27·AC28 은 "미검증" 으로 표시 / **B.** 모두 끝날 때까지 PR 2b 를 열어 둠 / **C.** Android 설정(T12a)만 확인 없이 2b 에 포함 | **A.** 그룹 화면은 로컬 스택으로 모두 검증되고, PR 을 오래 열어 두면 3단계 설계와 어긋난다. 3단계 **설계**는 진행하되 **구현**은 AC27 통과 전에 시작하지 않는다. AC28 은 3단계를 막지 않지만 README 에 Android 미확인을 유지한다. C 는 확인하지 못한 설정이 들어간다 |
| Q12 | 개발 프로젝트의 지역은 어디로 할까(나중에 못 바꿈) | **A.** 서울 / **B.** 도쿄 등 다른 지역 | **A.** 사용자와 가장 가깝다. 3단계 PowerSync 서버의 지역 선택지는 미확인이나, 개발 프로젝트는 새로 만들어 옮길 수 있어 되돌리는 비용이 작다 |

## 확정된 질문 (2단계 전체, 추천안으로 확정)

| # | 질문 | 추천 | 다르게 정하면 |
| --- | --- | --- | --- |
| Q1 | 로그인은 이메일 코드 하나로 시작할까 | **예** | Google 을 넣으면 iOS 출시 전 Apple 등 동등한 로그인이 필요하다. Apple 을 넣으면 연 99 USD 와 토큰 폐기 구현이 추가된다 |
| Q2 | 계정 없이 장보기를 계속 쓰고, 로그아웃해도 기기 목록을 남길까 | **예** | 로그인을 필수로 하면 3단계는 단순해지지만 오프라인 첫 사용이 막히고 심사 5.1.1(v) 위험이 생긴다 |
| Q3 | 그룹 생성·초대·참여를 온라인 전용으로 하고 "로컬 먼저 쓰기" 의 예외로 인정할까 | **예** | 오프라인 생성을 허용하면 큐와 되돌리기를 만들고 3단계에서 버린다 |
| Q4 | 도메인을 살까(실제 메일에 필요) | **예. 2b 가 끝나기 전까지** | 사지 않으면 개발 컴퓨터에서만 로그인할 수 있고 3단계의 실제 기기 확인이 막힌다. 초대 링크·삭제 웹 페이지에도 쓰인다 |
| Q5 | 초대는 코드만 할까 | **예** | 링크까지 하면 도메인, Apple 유료 계정, 플랫폼별 설정이 2단계에 들어온다 |
| Q6 | 초대 발급은 소유자만 할까 | **예** | 구성원도 허용하면 편하지만 내보낸 사람을 다른 구성원이 다시 부를 수 있다. RPC 조건과 AC9 변경 |
| Q7 | 한도는 코드 7일·10명, 그룹 정원 20명, 1인당 그룹 10개로 할까 | **예** | 숫자만 바꾸면 된다. 늘리면 유출된 코드의 피해가 커진다 |
| Q8 | 소유자가 계정을 삭제하면 가장 오래된 구성원에게 자동으로 넘길까 | **예** | 먼저 넘기게 하면 삭제가 번거로워지고, 그룹을 지우면 남은 가족이 데이터를 잃는다 |
| Q9 | PR 2개(2a, 2b)로 나눌까 | **예** | 하나로 하면 권한과 화면을 한꺼번에 검수해야 한다 |
| Q10 | Android SDK 를 지금 설치할까(1단계에서 "2단계 시작 전" 으로 결정) | **2b 전까지** | 미루면 보안 저장소·네트워크 권한 문제가 뒤늦게 드러난다 |
