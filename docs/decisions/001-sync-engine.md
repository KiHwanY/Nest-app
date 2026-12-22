# ADR 001 — 동기화 엔진 선정

> 상태: **승인됨** — 2026-12-22 사용자가 1순위(PowerSync + Supabase)로 확정
> 작성: architect / 작성일·근거 확인일: 2026-12-21
> 관련: [architecture.md](../architecture.md), [stage-0.md](../stages/stage-0.md)

## 1. 배경

Nest 는 local-first 앱이다. UI 는 로컬 SQLite 만 읽고, 쓰기는 로컬에 먼저 기록한 뒤 동기화 큐를 통해 서버로 올린다. 가족·룸메이트 단위(보통 2~6명) 그룹이 장보기 목록과 가계부를 공유하며, 오프라인에서 쓴 내용이 재연결 시 자동으로 합쳐져야 한다. 3단계에서 **필드 단위 충돌 정책**(체크 여부, 수량, 담당자, 삭제 vs 수정)을 정의해야 하므로, 엔진이 필드 단위 병합을 지원하거나 최소한 방해하지 않아야 한다.

## 2. 조건

| # | 조건 | 필수 여부 |
| --- | --- | --- |
| C1 | 무료 티어 또는 셀프호스팅 가능 | 필수 |
| C2 | Flutter/Dart SDK **공식** 지원 | 필수 |
| C3 | 오프라인 쓰기(로컬 영속 큐) 지원 | 필수 |
| C4 | 충돌 해결 방식이 문서화되어 있음 | 필수 |
| C5 | 그룹 단위 서버 측 권한 규칙 | 필수 (CLAUDE.md 보안 규칙) |
| C6 | 로컬 저장소가 SQLite(가능하면 drift 통합) | 강한 선호 (확정 스택) |
| C7 | PostgreSQL 이외 백엔드 검토 | 검토 항목 |

## 3. 후보

공식 문서로 확인한 결과를 기준으로 후보를 추렸다. "미확인" 은 공식 문서에서 확인하지 못한 항목이다.

### 3.1 PowerSync (+ Supabase 또는 다른 Postgres/MongoDB/MySQL 백엔드)
- Dart/Flutter SDK `powersync` 2.6.5, 발행자 powersync.com(검증됨), Apache-2.0, Android·iOS 포함 6개 플랫폼. 웹 지원만 beta. [pub.dev/powersync](https://pub.dev/packages/powersync)
- 로컬 쓰기는 SDK 가 업로드 큐에 기록하고, 앱이 구현한 업로더(`uploadData` / `getNextCrudTransaction()` → `complete()`)가 **자체 백엔드 쓰기 엔드포인트**로 보낸다. [Flutter SDK 레퍼런스](https://docs.powersync.com/client-sdks/reference/flutter)
- 충돌: 기본은 서버가 받은 순서 기준 **필드 단위 last-write-wins**. 그 외 정책은 백엔드에서 직접 구현(타임스탬프 비교, 필드별 규칙, 충돌 테이블 후 사용자 선택). [Handling update conflicts](https://docs.powersync.com/handling-writes/handling-update-conflicts), [Custom conflict resolution](https://docs.powersync.com/handling-writes/custom-conflict-resolution)
- 읽기 권한: Sync Streams 쿼리가 `auth.user_id()`(JWT `sub`)와 멤버십 테이블 서브쿼리/조인으로 사용자별 동기화 범위를 정한다. [Sync Streams 쿼리](https://docs.powersync.com/sync/streams/queries), [개요](https://docs.powersync.com/sync/streams/overview)
- 쓰기 권한: 백엔드가 강제한다. Supabase 조합에서는 업로더가 Supabase 클라이언트로 쓰고 **RLS** 가 쓰기를 검사한다. Flutter 데모 있음(`demos/supabase-todolist`, `demos/supabase-todolist-drift`). [Supabase + PowerSync](https://docs.powersync.com/integration-guides/supabase-+-powersync)
- drift: `drift_sqlite_async` 0.3.1(발행자 powersync.com, drift >=2.28.0 <3.0.0). PowerSync 문서상 ORM 지원은 **beta**. local-only 테이블에 `viewName` 을 쓰면 `watch()` 가 갱신되지 않을 수 있어 `transformTableUpdates` 가 필요하다. 마이그레이션 처리는 문서에 없어 스파이크로 확인했다(2026-12-22): 컬럼 추가는 PowerSync `Schema` 만 바꾸면 되고 SQL 마이그레이션이 필요 없다. [stage-1 스파이크 결과](../stages/stage-1.md#스파이크-결과), [Flutter ORM support](https://docs.powersync.com/client-sdks/orms/flutter-orm-support), [pub.dev/drift_sqlite_async](https://pub.dev/packages/drift_sqlite_async)
- 비용: Cloud Free $0(월 2GB 동기화, 500MB 호스팅, 동시 접속 50, **1주 비활성 시 프로젝트 비활성화**), Pro $49/월부터. 셀프호스팅 Open Edition 무료. [가격](https://www.powersync.com/pricing)
- 라이선스: 클라이언트 SDK Apache-2.0, 서버(PowerSync Service)도 **Apache-2.0**(2026-11-03 에 FSL-1.1-ALv2 에서 전환. 그 전에 나온 버전은 해당 버전의 LICENSE 를 따름). Open Edition 문서는 beta 로 표기. [Licensing terms](https://www.powersync.com/legal/licensing-terms), [LICENSE](https://github.com/powersync-ja/powersync-service/blob/main/LICENSE) (2026-12-22 확인), [Self-hosting](https://docs.powersync.com/intro/self-hosting)
- 백엔드: Postgres, MongoDB, MySQL, SQL Server, Azure DocumentDB(alpha). [가격 페이지 Open Edition 항목](https://www.powersync.com/pricing)
- 조합할 Supabase Free: 프로젝트 2개, DB 500MB, Auth 50,000 MAU, Edge Functions 50만 회, **1주 비활성 시 일시정지**. [Supabase 가격](https://supabase.com/pricing)

### 3.2 ElectricSQL (Electric Sync)
- 공식 클라이언트는 TypeScript·Elixir 뿐이며 Dart/Flutter 는 문서에 없다. [Writes 가이드](https://electric.ax/docs/guides/writes)
- Electric 은 **읽기 경로만 동기화**하고 쓰기 경로 동기화는 하지 않는다. 오프라인 쓰기는 앱이 직접 구현해야 한다(같은 문서).
- 커뮤니티 Dart 클라이언트 `electricsql` 0.8.2 는 미검증 업로더, **discontinued** 표시, 마지막 발행 약 2년 전. [pub.dev/electricsql](https://pub.dev/packages/electricsql)
- 2026 변화: 도메인이 electric.ax 로 옮겨졌고 제품이 "sync 기반 에이전트 플랫폼"으로 바뀌었으며, 2026-08-11 자로 Neon at Databricks 합류를 공지했다. [electric.ax](https://electric.ax/) Electric Cloud 상태는 출처끼리 다르다. PowerSync 블로그(경쟁사, 2026-08-12)는 Electric Cloud 가 종료됐다고 쓰지만, electric.ax 가격 페이지에는 PAYG 플랜이 아직 있다. 그래서 **미확인**으로 둔다. [PowerSync 블로그](https://powersync.com/blog/migrate-from-electric-cloud-to-powersync-cloud), [electric.ax/pricing](https://electric.ax/pricing)
- 결론: C2·C3 불충족. **제외.**

### 3.3 CRDT 기반 자체 구성 (`sqlite_crdt` + `crdt_sync`, 발행자 cachapa.net)
- `sqlite_crdt` 3.0.4(약 13개월 전), Apache-2.0. 모든 테이블에 `is_deleted`, `hlc`, `modified` 컬럼이 자동 추가되고 삭제는 플래그(soft delete) 방식이다. [pub.dev/sqlite_crdt](https://pub.dev/packages/sqlite_crdt), [sql_crdt](https://pub.dev/packages/sql_crdt)
- `crdt_sync` 1.0.10(약 2년 전): WebSocket 하나로 델타 변경을 주고받는다. 서버는 Dart(Shelf 등)로 직접 띄운다. **인증·권한 훅은 문서에 없다.** [pub.dev/crdt_sync](https://pub.dev/packages/crdt_sync)
- 서버 저장소는 `postgres_crdt` 3.0.3(Postgres) 또는 SQLite. [pub.dev/postgres_crdt](https://pub.dev/packages/postgres_crdt)
- 충돌: HLC 기반. 행마다 `hlc` 컬럼이 하나라서 **행 단위 LWW로 보이지만, 공식 문서에 병합 단위가 명시되어 있지 않다 → 미확인.** [crdt](https://pub.dev/packages/crdt)
- drift 통합 없음(자체 sqflite 기반). 백엔드 운영(서버 호스팅, 인증, 그룹 권한)을 모두 직접 만들어야 한다.
- 결론: 조건은 형식상 맞지만 유지보수 신호가 약하고(최근 발행 13~24개월 전) 권한 계층이 비어 있다. 필드 단위 정책도 직접 구현해야 한다. **비추천(학습·대안용).**

### 3.4 Firebase Cloud Firestore (비-Postgres, NoSQL 문서 DB)
- `cloud_firestore` 7.3.0, 발행자 firebase.google.com(검증됨). [pub.dev/cloud_firestore](https://pub.dev/packages/cloud_firestore)
- Android/iOS 에서 오프라인 퍼시스턴스가 **기본 활성**이다. 오프라인 쓰기는 큐에 쌓였다가 재연결 시 동기화된다. 같은 문서에 대한 충돌은 **last write wins**. 캐시 기본 100MB이고, 넘으면 오래된 미사용 문서를 정리한다(무제한 설정 가능). [오프라인 데이터](https://firebase.google.com/docs/firestore/manage-data/enable-offline)
- 권한: Security Rules 에서 `get()`/`exists()` 로 다른 문서(예: 그룹 멤버 문서)를 참조할 수 있다. 요청당 10회(일괄 20회) 제한. [Rules conditions](https://firebase.google.com/docs/firestore/security/rules-conditions)
- 비용: Spark 무료(저장 1GiB, 쓰기 2만/일, 읽기 5만/일, 삭제 2만/일, egress 10GiB/월). **Cloud Functions 는 Spark 에서 사용 불가**(서버 트리거 푸시를 쓰려면 Blaze 필요). FCM 무료. [Firebase 가격](https://firebase.google.com/pricing)
- 로컬 저장소가 SQLite/drift 가 아니라 Firestore 내부 캐시다. 확정 스택(SQLite, Repository → 로컬 DB)과 어긋나고, 캐시는 "진실의 원천"이 아니어서 정리될 수 있다. 셀프호스팅 불가(에뮬레이터만).
- 결론: 조건 C1~C5 충족, C6 불충족. **2순위 대안.**

### 3.5 Couchbase Lite + Sync Gateway (비-Postgres)
- Dart/Flutter SDK(`cbl`, `cbl_flutter`)는 **커뮤니티 프로젝트**다. Couchbase 개발자 페이지에 "공식 지원 아님"으로 적혀 있다. 안정판은 3.x이고 4.0 은 dev 프리릴리스 단계다. [Couchbase 개발자 페이지](https://developer.couchbase.com/learn/flutter-dart-sdk-app-services), [pub.dev cbl 문서](https://pub.dev/documentation/cbl/latest/)
- 결론: C2 불충족. **제외.** (충돌 해결·권한 모델은 강력하지만 SDK 공식성이 조건 미달)

### 3.6 Turso / libSQL embedded replicas (비-Postgres, SQLite 계열)
- Flutter 패키지는 `libsql_dart`(커뮤니티 저장소 arlyon/libsql_dart). Turso 문서는 replica 에서 실행한 쓰기 트랜잭션이 primary 로 전달된다고 설명한다. 즉 **표준 embedded replica 로는 오프라인 쓰기를 할 수 없다.** [Flutter 레퍼런스](https://docs.turso.tech/sdk/flutter/reference), [Embedded replicas](https://docs.turso.tech/features/embedded-replicas)
- 오프라인 쓰기를 지원하는 Turso Sync 의 SDK 는 TypeScript·Go·Python 이며 Dart 는 확인하지 못했다(미확인). 2026년에 Turso 가 Supabase 에 합류했다는 배너를 확인했지만 세부 사항은 미확인. [Turso 블로그](https://turso.tech/blog/introducing-offline-writes-for-turso)
- 결론: C2·C3 불충족. **제외.**

### 3.7 Instant (InstantDB)
- 공식 SDK 는 JavaScript/React/React Native 뿐이다. Flutter 는 커뮤니티 패키지(`flutter_instantdb` 등)만 있다. [Instant README](https://raw.githubusercontent.com/instantdb/instant/HEAD/README.md), [flutter_instantdb 문서](https://pub.dev/documentation/flutter_instantdb/latest)
- 결론: C2 불충족. **제외.**

## 4. 비교표

| 항목 | PowerSync (+Supabase) | ElectricSQL | CRDT 자체 구성 (sqlite_crdt + crdt_sync) | Firestore | Couchbase Lite | Turso/libSQL | Instant |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 비용 (무료/셀프호스팅) | Cloud Free $0(1주 비활성 시 비활성화) / Open Edition 무료. Supabase Free(1주 비활성 시 일시정지) | Cloud PAYG(월 $5 미만 면제), 상태 상충·미확인 | 무료(직접 호스팅 비용만) | Spark 무료(일 쓰기 2만/읽기 5만), Functions 는 Blaze | 미확인 | 미확인 | 미확인 |
| Flutter SDK 공식·성숙도 | **공식**, 2.6.5, 모바일 안정, 웹 beta | 없음(커뮤니티 패키지 discontinued) | 개인 검증 발행자, 최근 발행 13~24개월 전 | **공식**, 7.3.0 | 커뮤니티(비공식) | 커뮤니티 | 커뮤니티 |
| 오프라인 쓰기 | O (영속 업로드 큐) | X (읽기 경로만) | O | O (기본 활성 큐) | O | X (embedded replica) / Dart 미확인 | 미확인 |
| 충돌 해결 | 기본 **필드 단위 LWW**(서버 수신 순), 백엔드에서 커스텀 | 해당 없음(앱 책임) | HLC 기반, 병합 단위 미확인(행 단위 추정) | 문서 단위 LWW | 미확인(조건 미달로 조사 생략) | 해당 없음 | 미확인 |
| 셀프호스팅 | O (Apache-2.0, Open Edition beta) | O (조사 범위 밖) | O (필수) | X | O (Sync Gateway) | O (libSQL) | 미확인 |
| 백엔드 종류 | Postgres, MongoDB, MySQL, SQL Server | Postgres | Postgres 또는 SQLite(Dart 서버) | Firestore(NoSQL) | Couchbase(NoSQL) | libSQL(SQLite) | Instant(자체) |
| 그룹 권한(서버) | 읽기: Sync Streams(멤버십 조인) / 쓰기: 백엔드(RLS) | 해당 없음 | **없음(직접 구현)** | Security Rules(`get()` 멤버십 확인) | 미확인 | 미확인 | 미확인 |
| drift 통합 | O (`drift_sqlite_async`, beta) | X | X | X (SQLite 아님) | X | X | X |

## 5. 추천

### 1순위: PowerSync + Supabase (Postgres + Supabase Auth + RLS)

근거
1. **확정 스택과 맞는 유일한 공식 후보.** 로컬이 SQLite이고, drift 통합이 PowerSync 공식 패키지로 제공된다(beta). "UI 는 로컬 DB 만 읽는다", "Repository → 로컬 DB" 규칙을 그대로 지킬 수 있다.
2. **필드 단위 정책의 출발점이 좋다.** 기본값이 필드 단위 LWW 라서 서로 다른 필드를 동시에 고친 경우(A는 체크, B는 수량 변경)가 자연스럽게 합쳐진다. 3단계의 필드별 예외 규칙(예: 체크는 true 우선, 삭제 vs 수정은 삭제 우선 또는 부활)은 Supabase 쪽 RPC/트리거로 구현할 수 있다.
3. **그룹 권한의 이중 강제.** 읽기 범위는 Sync Streams 의 `group_members` 조인으로, 쓰기는 Postgres RLS 로 서버에서 강제한다. 보안 규칙을 충족한다.
4. **소규모 그룹에 무료 티어로 충분.** 가족·룸메이트 몇 그룹이면 PowerSync Free(동시 접속 50, 월 2GB)와 Supabase Free 범위 안에 든다. 나중에 비용 문제가 생기면 Open Edition 셀프호스팅으로 옮길 수 있다.
5. **백엔드 선택지.** PostgreSQL 외에 MongoDB·MySQL 도 지원해 백엔드 종속이 상대적으로 낮다.

주의점
- 두 무료 티어 모두 **1주 비활성 시 정지**된다. 개발 중 공백이 생기면 수동으로 재활성화해야 한다(운영 전 유료 전환 또는 셀프호스팅 검토).
- drift 통합과 Open Edition 은 beta 다. drift 마이그레이션 방식은 공식 문서에 없어 2026-12-22 스파이크로 확인했다(테이블은 PowerSync 가 뷰로 만들고 drift 의 `onCreate`/`onUpgrade` 는 비워 둔다). 뷰라서 SQL DEFAULT, NOT NULL, UPSERT, 갱신 행 수를 쓸 수 없다. 자세한 내용은 [stage-1 스파이크 결과](../stages/stage-1.md#스파이크-결과).
- 쓰기 경로(업로더 → Supabase)는 앱이 직접 구현한다. 업로드 실패(RLS 거부 42501 등)를 처리하는 정책이 3단계 설계에 필요하다.

### 2순위: Firebase Cloud Firestore

- 장점: 공식 SDK, 오프라인 기본 활성, Security Rules 로 그룹 권한 처리, FCM(5단계 푸시)과 같은 플랫폼, 백엔드 코드 거의 불필요.
- 단점: 로컬 저장소가 SQLite/drift 가 아니어서 확정 스택(로컬 DB 계층)을 바꿔야 한다. 캐시가 정리될 수 있어 "로컬이 진실의 원천"이라는 원칙이 약해진다. 충돌이 문서 단위 LWW 라 필드 단위 정책을 쓰려면 필드별 `update()` 를 강제해야 한다(필드 단위 병합 동작은 공식 문서에서 명시 확인 못 함, 미확인). 셀프호스팅 불가, 서버 트리거 푸시는 Blaze 필요.
- 이런 경우 선택: SQLite 스택을 포기하더라도 백엔드 운영을 최소화하는 것이 더 중요할 때.

### 비추천 요약
- ElectricSQL: Flutter 공식 SDK 없음, 쓰기 동기화 없음, 2026 사업 방향 전환.
- CRDT 자체 구성: 인증·권한·서버 운영을 모두 직접 만들어야 하고 유지보수 신호가 약함.
- Couchbase Lite / Turso / Instant: Flutter SDK 가 비공식이거나 Dart 오프라인 쓰기를 지원하지 않음.

## 6. 결과·후속

| 단계 | 후속 작업 |
| --- | --- |
| 1 | 로컬 DB 를 `powersync` + `drift` + `drift_sqlite_async` 로 구성한다(연결 없이 로컬만 사용). 1단계 시작 전 스파이크: ① 연결 없이 로컬 CRUD·watch 가 되는지 ② drift 스키마와 PowerSync `Schema` 정의를 이중으로 관리하는 방식과 마이그레이션 ③ 연결 전 쓰기가 업로드 큐에 쌓이는 동작(3단계에서 업로드되어도 되는지). **완료(2026-12-22):** ① 된다 ② 이중 정의를 일치 테스트로 검사, 컬럼 추가에 마이그레이션 불필요 ③ 동기화 테이블은 큐에 쌓이고 localOnly 는 쌓이지 않음. 결과는 [stage-1.md](../stages/stage-1.md#스파이크-결과). |
| 2 | Supabase 프로젝트(Auth, `groups`/`group_members`/초대 테이블, RLS). 계정·키 생성은 사용자가 직접 하고, 키는 `--dart-define-from-file` 로만 주입한다. |
| 3 | PowerSync 인스턴스 생성과 Supabase Auth 연동(1주 비활성 시 정지되므로 2단계에서 만들지 않음). Sync Streams(그룹 멤버십 기반), 업로더(`uploadData`), 필드 단위 충돌 정책(서버 RPC/트리거), 오프라인 → 재연결 QA. 1단계 로컬 데이터를 synced 테이블로 복사(stage-1.md 결정 1). 같은 이름의 localOnly 테이블을 synced 로 바꾸면 데이터가 삭제되므로 금지. |
| 공통 | `lib/sync` 에 `SyncEngine` 인터페이스를 두고 PowerSync 의존을 그 안에 가둔다(architecture.md 원칙 5). 2순위로 바꿔야 할 때의 비용을 `lib/sync` 와 data 계층으로 한정한다. |

재검토 조건: PowerSync 무료 티어·라이선스 변경, drift 통합 중단, Flutter SDK 의 iOS/Android 지원 이슈.

## 7. 근거 링크 (확인일 2026-12-21)

- PowerSync: [pub.dev/powersync](https://pub.dev/packages/powersync) · [가격](https://www.powersync.com/pricing) · [Flutter SDK](https://docs.powersync.com/client-sdks/reference/flutter) · [충돌 처리](https://docs.powersync.com/handling-writes/handling-update-conflicts) · [커스텀 충돌](https://docs.powersync.com/handling-writes/custom-conflict-resolution) · [Sync Streams 개요](https://docs.powersync.com/sync/streams/overview) · [Sync Streams 쿼리](https://docs.powersync.com/sync/streams/queries) · [Supabase 통합](https://docs.powersync.com/integration-guides/supabase-+-powersync) · [Flutter ORM(drift)](https://docs.powersync.com/client-sdks/orms/flutter-orm-support) · [drift_sqlite_async](https://pub.dev/packages/drift_sqlite_async) · [라이선스](https://www.powersync.com/legal/licensing-terms) · [셀프호스팅](https://docs.powersync.com/intro/self-hosting)
- Supabase: [가격](https://supabase.com/pricing)
- ElectricSQL: [Writes 가이드](https://electric.ax/docs/guides/writes) · [가격](https://electric.ax/pricing) · [홈(Databricks 공지)](https://electric.ax/) · [pub.dev/electricsql](https://pub.dev/packages/electricsql) · [PowerSync 이전 가이드(경쟁사 주장)](https://powersync.com/blog/migrate-from-electric-cloud-to-powersync-cloud)
- CRDT: [sqlite_crdt](https://pub.dev/packages/sqlite_crdt) · [sql_crdt](https://pub.dev/packages/sql_crdt) · [crdt](https://pub.dev/packages/crdt) · [crdt_sync](https://pub.dev/packages/crdt_sync) · [postgres_crdt](https://pub.dev/packages/postgres_crdt)
- Firestore: [cloud_firestore](https://pub.dev/packages/cloud_firestore) · [오프라인](https://firebase.google.com/docs/firestore/manage-data/enable-offline) · [Rules conditions](https://firebase.google.com/docs/firestore/security/rules-conditions) · [가격](https://firebase.google.com/pricing)
- Couchbase: [개발자 페이지](https://developer.couchbase.com/learn/flutter-dart-sdk-app-services) · [cbl 문서](https://pub.dev/documentation/cbl/latest/)
- Turso: [Flutter 레퍼런스](https://docs.turso.tech/sdk/flutter/reference) · [Embedded replicas](https://docs.turso.tech/features/embedded-replicas) · [Offline writes 블로그](https://turso.tech/blog/introducing-offline-writes-for-turso)
- Instant: [README](https://raw.githubusercontent.com/instantdb/instant/HEAD/README.md) · [flutter_instantdb](https://pub.dev/documentation/flutter_instantdb/latest)
