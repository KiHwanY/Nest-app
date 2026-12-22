# Stage 2 — 인증 + 그룹

> 상태: **승인됨** (2026-12-22, 열린 질문은 모두 추천안대로 확정) — architect 작성 2026-12-22. 외부 사실의 확인일은 모두 2026-12-22 이다.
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
| 2a | 서버 스키마·권한·테스트, 로그인·계정 | T1~T7 | 로그인, 이름 저장, 로그아웃, 계정 삭제가 된다 |
| 2b | 그룹·초대 화면, 캐시, E2E | T8~T12 | 두 계정이 한 그룹에 모인다 |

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
| 3단계에서 버릴 것 | 캐시 테이블 3개와 갱신 코드(T8 의 일부) | 없음 | 큐 전체 |
| 위험 | 작음 | 인증·권한·동기화 문제가 섞임 | 큼 |

- 그룹 생성·초대·참여·탈퇴는 **권한 자체를 바꾸는 일**이라 서버 판정이 먼저다. "쓰기는 로컬에 먼저" 규칙의 **명시적 예외**로 두며, 3단계 이후에도 온라인 RPC 로 유지한다. 사용자가 승인했다(Q3).
- 흐름은 `RPC 성공 → 서버에서 내 그룹 전체 조회 → 한 트랜잭션으로 캐시 교체 → watch → UI`. RPC 응답을 화면에 직접 넣지 않는다.
- 갱신 시점: 로그인 직후, 앱 복귀, 그룹 화면 진입, 당겨서 새로고침, 변경 성공 뒤. 실시간이 아니므로 다른 사람의 변경은 다음 갱신 때 보인다.
- 캐시는 `cache_*` 이름의 localOnly 테이블에 둔다. 사용자 원본인 `local_*` 과 달리 **언제 지워도 서버에서 복구된다.** 3단계 synced 이름(`profiles`, `groups`, `group_members`)은 비워 둔다.
- 캐시 행마다 `account_id` 를 넣고 현재 계정으로 거른다. 응답을 쓰기 전에 요청한 계정이 아직 로그인 중인지 확인해, 늦은 응답이 다른 계정에 섞이지 않게 한다.
- 3단계에서 남는 것: 서버 스키마·RLS·RPC, 인증, domain 인터페이스, 화면. 바뀌는 것: `data/` 의 조회 테이블과 갱신 코드.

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
lib/
  core/backend/      backend_config.dart, backend_client.dart, secure_session_storage.dart(설치 ID 포함)
  features/auth/
    domain/          auth_status, email_address, display_name, auth_repository
    data/            supabase_auth_repository, profile_cache_table
    presentation/    email_screen, code_screen, display_name_screen, account_screen, auth_notifier
  features/groups/
    domain/          group, group_member, group_name, invite_code, group_repository
    data/            supabase_group_repository, group_cache_tables
    presentation/    groups_screen, group_detail_screen, join_group_screen, groups_notifier, widgets/
```

의존 규칙 추가(`import_rules_test.dart`): `supabase_flutter` 는 `lib/core/backend` 와 `features/*/data` 만, `flutter_secure_storage` 는 `lib/core/backend` 만. Supabase 타입은 domain·presentation 으로 나가지 않는다.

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
// features/groups/domain (엔티티는 freezed)
enum GroupRole { owner, member }
// Group: String id, String name, GroupRole myRole, List<GroupMember> members
// GroupMember: String userId, String displayName, GroupRole role
// Invite: InviteCode code, DateTime expiresAt, int remainingUses
// 값 타입: GroupName(최대 30자), InviteCode(정규화, String get formatted). static tryParse(String)
enum GroupFailure { offline, notAllowed, invalidInvite, rateLimited, groupFull, limitReached, unknown }
abstract interface class GroupRepository {
  Stream<List<Group>> watchGroups(); // 로컬 캐시만 읽음
  Future<void> refresh();
  Future<String> create(GroupName name, {required String requestId}); // 재시도에 같은 requestId
  Future<void> rename(String groupId, GroupName name);
  Future<Invite> getOrCreateInvite(String groupId, {bool renew = false});
  Future<void> revokeInvite(String groupId);
  Future<String> join(InviteCode code); // 그룹 id
  Future<void> leave(String groupId);
  Future<void> removeMember(String groupId, String userId);
  Future<void> transferOwnership(String groupId, String userId);
  Future<void> delete(String groupId);
}
```

초대 코드는 캐시에 저장하지 않는다. 일회성 명령 결과로만 보여 주므로 "UI 는 로컬 DB 만" 의 대상인 지속 데이터가 아니다.

### 서버 스키마

모든 `id` 는 uuid 단일 기본 키다. PowerSync 가 텍스트 `id` 하나를 요구하고 복합 키를 지원하지 않기 때문이다. [Client ID](https://docs.powersync.com/sync/advanced/client-id) 그룹·멤버 id 는 앱이 UUID v7 로 만들어 보내므로 재시도해도 중복이 생기지 않는다. 시각은 서버 `now()` 로 쓴다.

| 테이블 | 컬럼 | 제약 |
| --- | --- | --- |
| `profiles` | `id`(= 사용자 id), `display_name`, `updated_at`, `deleted_at` | `auth.users` 로의 외래 키는 **두지 않는다**(계정 삭제 뒤에도 4단계 정산 기록의 참조가 필요) |
| `groups` | `id`, `name`, `updated_at`, `deleted_at` | |
| `group_members` | `id`, `group_id`, `user_id`, `role`, `joined_at`, `updated_at`, `deleted_at` | `(group_id, user_id)` UNIQUE, `user_id → profiles.id`, 살아 있는 `owner` 는 그룹당 1명(부분 UNIQUE), `user_id` 인덱스 |
| `group_invites` | `id`, `group_id`, `code`, `expires_at`, `used_count`, `max_uses`, `revoked_at`, `created_at` | `code` UNIQUE. 동기화 대상 아님 |
| `private.invite_attempts` | `user_id`, `code`, `attempted_at` | 1시간 지난 행은 다음 호출 때 정리. 동기화 대상 아님 |

이름 길이는 앱이 grapheme 으로 세고, 서버는 숨은 문자와 공백을 정리한 뒤 1~200 코드포인트이고 보이는 글자가 있는지 검사한다(앱의 `core/text/visible_text.dart` 와 같은 규칙). 이모지 하나가 여러 코드포인트라 서버가 더 느슨해야 한다.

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

**계정 삭제**(한 트랜잭션): 소유한 그룹은 가장 먼저 참여한 구성원에게 넘기고, 혼자인 그룹은 이름을 "삭제된 그룹" 으로 바꾸고(이름은 1자 이상이어야 하므로 비우지 않는다) soft delete → 내 멤버십 soft delete → `display_name` 을 "탈퇴한 구성원" 으로 바꿈 → 초대 시도 기록 삭제 → `auth.users` 행 삭제. 삭제 뒤에도 발급된 JWT 는 만료까지 유효하므로 [User data](https://supabase.com/docs/guides/auth/managing-user-data) `require_user()` 는 `auth.users` 에 행이 있는지 확인하고, 멤버십이 없으니 RLS 로도 그룹을 읽을 수 없다(이름이 지워진 자기 프로필 행만 보인다). RPC 에서 `auth.users` 를 지울 권한이 있는지는 **미확인**이라 T1 에서 확인한다. 안 되면 secret key 를 쓰는 Edge Function 으로 바꾼다.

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
- 스키마는 마이그레이션 파일로만 바꾼다. 개발 프로젝트에는 사용자 승인 후 `supabase db push` 로 수동 배포한다. 공개 저장소이므로 배포용 비밀값을 CI 에 넣지 않는다.

### 화면

장보기가 첫 화면인 것은 그대로다. 앱바에 그룹 아이콘을 추가한다. 하단 탭은 가계부가 생기는 4단계에 넣는다.

```
장보기 ─[그룹 아이콘]─┬ 로그아웃 상태 → 이메일 → 코드 6자리 → (처음이면) 이름 → 그룹 목록
                      └ 로그인 상태 ─────────────────────────────────────────→ 그룹 목록
그룹 목록 ─ [만들기] [코드로 참여] [계정]
그룹 상세 ─ 구성원 / 소유자: 초대 코드(복사·재발급·취소), 이름 변경, 내보내기, 넘기기, 삭제 / 구성원: 나가기
계정 ─ 이름 변경, 로그아웃, 계정 삭제
```

| 상황 | 동작 |
| --- | --- |
| 서버 설정 없음 | 그룹 화면에 "이 빌드에는 서버 설정이 없어요". 장보기는 정상 |
| 오프라인 조회 | 캐시를 그대로 보이고 "오프라인이에요. 마지막으로 받은 정보예요" 표시 |
| 오프라인 변경, 10초 시간 초과 | "인터넷에 연결한 뒤 다시 시도해 주세요". 입력값 유지, 같은 `requestId` 로 재시도 |
| 틀린 로그인 코드 / 재요청 제한 | 입력칸 아래 "코드가 틀렸거나 만료됐어요" / 남은 초 표시 |
| 참여 요청의 응답을 받지 못함 | 먼저 `accept_invite` 만 같은 `member_id` 로 다시 보낸다(기록을 반복하면 남은 횟수가 준다). `attempt_required` 가 오면 이미 참여해 기록이 지워졌을 수 있으므로 기록부터 다시 보낸다. 참여했다면 `already_member` 가 온다 |
| 초대 `invalid` / 시도 기록 `false` / `group_full` | "코드가 틀렸거나 만료됐어요" / "잠시 후 다시 시도해 주세요" / "그룹 인원이 가득 찼어요" |
| 내보내짐·그룹 삭제됨 | 다음 갱신에서 목록에서 사라진다. 상세 화면이면 목록으로 돌아가 안내 |
| 변경 성공, 갱신 실패 | 실패로 표시하지 않는다. "변경됐어요. 목록은 연결되면 갱신돼요" |
| 되돌릴 수 없는 동작 | 삭제·내보내기·나가기·넘기기는 확인 창. 계정 삭제는 "삭제" 입력 |

1단계에서 배운 점: 오류는 **해당 입력칸이나 버튼 옆에** 표시하고 장보기의 실행 취소 SnackBar 를 지우지 않는다(QA D1). 처리 중에는 버튼을 막아 두 번 보내지 않는다. 로그에는 오류 종류만 남기고 이메일·코드·토큰·이름은 남기지 않는다.

테스트용 Key: `shopping.openGroups`, `auth.email`, `auth.code`, `auth.displayName`, `auth.submit`, `auth.error`, `groups.screen`, `groups.create`, `groups.join`, `groups.offline`, `group.invite.code`, `account.signOut`, `account.delete`.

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
- 2a 에는 그룹 화면이 없어 앱바에 계정 아이콘(`shopping.openAccount`)을 둔다. 2b 에서 그룹 아이콘으로 바꾼다.
- 로그인·이름·계정은 한 경로(`/account`)에서 상태에 따라 바뀐다. 별도 화면 파일 대신 `presentation/widgets/` 의 폼으로 나눴다.
- 연결 끊김 오류를 구분하고 테스트에서 가짜 서버를 쓰려고 `http`(이미 간접 의존성)를 직접 의존성에 추가했다.

## 사용자가 직접 준비할 것

| # | 준비 | 비용 | 필요한 때 |
| --- | --- | --- | --- |
| P1 | Supabase CLI 설치 허락. Docker 엔진은 실행 중임을 확인함(Docker Desktop, 2026-12-22) | 없음. Docker Desktop 을 쓰면 라이선스 조건은 미확인 | **T1 전** |
| P2 | Supabase 가입, 개발 프로젝트 생성(지역 선택), 로컬에서 `supabase login` | $0 | AC27 |
| P3 | 도메인 구입 | 연 단위 유료, 금액은 등록 업체마다 다름(미확인) | AC27 |
| P4 | Resend 가입, 도메인 DNS 인증, SMTP 값을 Supabase 대시보드에 직접 입력 | $0 (하루 100통) | AC27 |
| P5 | Android SDK 설치 (stage-1 Q8 에서 2단계 시작 전으로 결정) | $0 | AC28 |
| - | Apple Developer Program | 연 99 USD | **2단계에는 불필요.** 6단계 |

비밀번호, DB 비밀번호, secret key, SMTP 키는 대화나 파일로 전달하지 않는다.

## 작업 분할

예상은 stage-1 과 같은 기준의 작업 크기이며 실측이 아니다.

| ID | 작업 | 산출물 | 예상 |
| --- | --- | --- | --- |
| T1 | 스파이크: 로컬 스택 기동, 앱에서 코드 로그인, Keychain 저장(시뮬레이터 권한 포함), 만료 토큰 오프라인 시작, RPC 의 `auth.users` 삭제, CI 에서 스택 기동 | 결과를 이 문서에 기록 (architect) | 4h |
| T2 | 테이블, 인덱스, grant, RLS, `private` 함수와 pgTAP | `supabase/migrations`, `tests` | 4h |
| T3 | 프로필·그룹·구성원 RPC 와 pgTAP | 위와 같음 | 4h |
| T4 | 초대 RPC, 계정 삭제 RPC 와 pgTAP | 위와 같음 | 4h |
| T5 | HTTP 침투·동시성 테스트, CI 의 별도 job | `test_backend/`, `ci.yml` | 4h |
| T6 | 서버 설정, 클라이언트, 보안 저장소, auth domain·data 와 테스트, import 규칙 | `core/backend`, `features/auth/{domain,data}` | 4h |
| T7 | 로그인·이름·계정 화면과 위젯 테스트 → **PR 2a** | `features/auth/presentation` | 4h |
| T8 | 캐시 테이블, 그룹 domain·data 와 테스트(계정 격리, 늦은 응답) | `features/groups/{domain,data}` | 4h |
| T9 | 그룹 목록·생성·참여 화면과 위젯 테스트 | `features/groups/presentation` | 4h |
| T10 | 그룹 상세, 초대, 구성원 관리와 위젯 테스트 | 위와 같음 | 4h |
| T11 | iOS E2E, 1단계 회귀, README 실행 방법 → **PR 2b** | `integration_test/group_flow_test.dart` | 3h |
| T12 | 개발 프로젝트 배포와 실제 메일 확인, Android 설정(INTERNET 권한, 세션 백업 제외) | 설정, AC27·AC28 | 3h |

## 완료 기준 (AC)

"로컬 스택" 은 `supabase start` 상태, A 는 소유자, B 는 구성원, C 는 외부인이다. `<defs>` 는 `--dart-define-from-file=dart_defines.local.json`.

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
| AC19 | 캐시 격리 | Repository 테스트: A 로 갱신 → 로그아웃 → C 로그인, A 의 응답을 로그아웃 뒤에 도착시킴 | C 에게 A 의 그룹 0건, 늦은 응답으로 쓴 행 0, `local_shopping_items` 변화 0 |
| AC20 | 만료 토큰 오프라인 시작 | 로컬 스택의 토큰 수명을 짧게 해 로그인 → 만료 → `supabase stop` → 앱 재시작 → 스택 재기동 | 장보기 추가 성공, 그룹 캐시 1건, 로그인 유지, 재기동 뒤 갱신 성공 |
| AC21 | 인증 장애 격리 | 위젯 테스트: 서버 설정 없음, 보안 저장소 예외, 응답 없음 | 세 경우 모두 `shopping.screen` 1개, 추가 성공, 예외 0 |
| AC22 | 실패 UI | 위젯 테스트: 각 변경에 offline·timeout·notAllowed 주입, 처리 중 두 번 탭, 실행 취소 SnackBar 가 뜬 채 실패 | 오류 1개 표시, 입력값 유지, 호출 1회, "실행 취소" 1개 유지 |
| AC23 | 입력 검증 | 이름·그룹 이름(공백, 최대, 최대+1, 이모지), 코드 `abcd-efgh`, `ABCD EFGH`, `OIL0-1234`, 7자, `U` 포함 | 거부, 허용, 거부, 허용 / 앞의 둘은 같은 값, `01101234`, 거부, 거부 |
| AC24 | iOS E2E | 전용 시뮬레이터에서 `flutter test integration_test/group_flow_test.dart -d <ID> <defs>`: A 로그인 → 그룹 생성 → 코드 발급 → 로그아웃 → B 로그인 → 참여. 1단계 E2E 2개도 파일별 실행 | 3개 모두 exit 0, 구성원 2명, 로컬 장보기 유지 |
| AC25 | 비밀값·계층 | `git grep -nE "sb_secret_[A-Za-z0-9]|eyJ[A-Za-z0-9_-]{20,}"`, `git ls-files 'dart_defines*' '*.env' 'supabase/.temp'`, `import_rules_test.dart`, 생성 파일을 뺀 `lib` 의 `wc -l` | 0건, 0개, 위반 0, 모두 250줄 이하 |
| AC26 | CI | PR 의 GitHub Actions: 기존 job + 서버 job(`supabase test db`, `flutter test test_backend <defs>`) | 두 job 모두 success, 저장소 비밀값 사용 0 |
| AC27 | 실제 메일 (**조건부**: P2~P4) | 개발 프로젝트에 배포, 팀원이 아닌 주소로 로그인. 노출 스키마가 `public` 뿐이고 `pg_graphql` 이 꺼져 있는지 확인(여러 RPC 를 한 트랜잭션에 묶으면 참여를 둘로 나눈 의미가 없어진다). AC5~AC7 을 개발 프로젝트에 재실행 | 코드 수신·로그인 성공, 침투 결과 동일. **3단계 시작 전 필수** |
| AC28 | Android (**조건부**: P5) | 에뮬레이터에서 AC24 | exit 0. SDK 가 없으면 미검증으로 표시 |

## 리스크·안전

| 리스크 | 영향 | 대응 |
| --- | --- | --- |
| RLS·RPC 실수(definer RPC 의 사용자 확인 누락 포함) | **다른 가족의 데이터 노출** | 쓰기는 RPC 만, 거부가 기본, AC5~AC9·AC14 를 CI 에서 매번 실행, reviewer 필수 확인 |
| 도메인 준비 지연, 메일 스팸 처리·한도 초과, Free 프로젝트 일시정지 | 로그인·그룹 변경 불가 | 장보기는 영향 없음. 개발은 로컬 스택으로 계속하고 AC27 만 보류, 일시정지는 수동 재개 |
| Keychain 이 서명·시뮬레이터 설정에 따라 실패, Android 백업에서 복원한 세션을 읽지 못함 | 로그인 유지 불가 | T1 에서 확인, 백업에서 세션 제외, 읽기 실패 시 로그아웃 처리, AC21 로 장보기 격리 |
| 개발 서버에 파괴적 명령(`db reset --linked`, 원격 테스트) | 데이터 삭제 | 로컬에서만 실행. 원격 `db push` 는 매번 사용자 승인 |
| 로그인이 메일 코드뿐이라 심사용 계정을 주기 어려움 | 심사 지연 | 6단계에서 심사용 로그인 방법 설계 |

## 열린 질문 (모두 추천안으로 확정)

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
