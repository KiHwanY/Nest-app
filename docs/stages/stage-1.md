# Stage 1 — 로컬 전용 장보기 목록

> 상태: **승인됨** — architect 작성 2026-12-22, 사용자 승인 2026-12-22 (권장안대로 진행).
> 관련: [architecture.md](../architecture.md), [ADR 001](../decisions/001-sync-engine.md), [stage-0.md](stage-0.md)

## 목표

서버와 계정 없이 장보기 항목을 추가·수정·체크·삭제하고, 앱을 다시 켜도 그대로 남는 목록 화면을 완성한다.

## 범위

- 로컬 DB 구성: `powersync` + `drift` + `drift_sqlite_async` (연결 없이 로컬만 사용)
- 장보기 목록 **1개**. 항목 필드는 이름(필수)과 수량(선택, 자유 텍스트)
- 추가, 수정, 체크/해제, 삭제(soft delete)와 실행 취소, 완료 항목 비우기
- 로딩·빈 상태·오류 화면, 입력 검증
- `HomeScreen`, `AppInfo` 제거
- Repository 테스트(실제 SQLite), 위젯 테스트, iOS 시뮬레이터 E2E

## 범위 밖

- 로그인, 그룹, 담당자, 작성자 (2단계 이후), 동기화·서버 연결·충돌 해결 (3단계)
- 여러 목록, 메모, 카테고리, 사진, 가격, 검색, 수동 정렬, 품목 자동 완성
- 휴지통 화면, 오래된 삭제 행의 물리 정리
- 다크모드, 접근성 전수 점검, 다국어 (6단계)

## 스파이크 결과

메인 세션이 임시 프로젝트에서 2026-12-22 에 직접 실행했다. ADR 001 §6 의 세 질문에 대한 답이다.

환경: Flutter 3.50.1, Dart 3.14, powersync 2.6.5, drift·drift_dev 2.36.0, drift_sqlite_async 0.3.1, sqlite_async 0.14.8. Mac 호스트의 `flutter test` 와 iPhone 17 시뮬레이터(iOS 27.3)에서 출력이 같았다. 호스트에서도 네이티브 SQLite 와 PowerSync 확장이 별도 설정 없이 로드되므로 Repository 테스트를 `flutter test` 로 돌릴 수 있다. CI 의 Ubuntu 는 **미확인**이다(T1 에서 확인).

| 질문 | 결과 |
| --- | --- |
| ① 연결 없이 로컬만 쓸 수 있는가 | 된다. CRUD, `watch()` 갱신, 트랜잭션 롤백, 닫고 다시 열기 후 유지가 모두 정상. DateTime 은 `storeDateTimeAsText: true` 로 ISO 8601 UTC(밀리초) 저장·복원, bool 은 0/1 |
| ② 스키마 이중 관리와 마이그레이션 | PowerSync 가 `initialize()` 때 `ps.Schema` 로 뷰를 만들고 실제 데이터는 `ps_data__<table>` 에 둔다. drift 의 `onCreate`/`onUpgrade` 는 호출되지만 테이블을 만들면 안 되므로 비워 둔다. 컬럼 추가는 `ps.Schema` 만 바꾸면 되고 기존 행은 유지되며 새 컬럼은 NULL. 두 정의의 일치 검사 테스트가 필요하다 |
| ③ 연결 전 쓰기의 업로드 큐 | 동기화 테이블은 연결 전에도 모든 쓰기가 `ps_crud` 에 쌓이고 재시작 후에도 남는다(PUT 은 NULL 이 아닌 컬럼, PATCH 는 바뀐 컬럼). `localOnly` 테이블은 큐가 0. **같은 이름의 테이블을 localOnly 에서 synced 로 바꾸면 기존 행이 사라진다** |
| 추가: 로컬 → synced 복사가 되는가 | 된다(Mac 호스트에서만 확인). 로컬 테이블 정의를 유지한 채 synced 테이블을 추가하고, 한 트랜잭션에서 `INSERT ... SELECT` 로 `group_id` 를 채워 3건을 복사한 뒤 로컬을 비웠다. 값과 `id` 가 유지됐고 큐에는 현재 상태의 PUT 3건만 쌓였다 |

뷰라서 생기는 제약과 설계 반영:

| 제약 | 설계 반영 |
| --- | --- |
| `withDefault`(SQL DEFAULT)가 적용되지 않고 NULL 이 들어감 | 사용 금지. 모든 값을 Repository 가 명시한다. 일치 테스트가 검출 |
| NOT NULL 이 강제되지 않음. 필수 컬럼이 NULL 인 행 하나로 watch 전체가 오류 | 쓰기는 검증된 `ShoppingItemInput` 만 받는다. 조회는 필수 컬럼 `IS NOT NULL` 조건을 포함한다. 이후 추가하는 컬럼은 항상 nullable |
| `insertOnConflictUpdate` 실패("cannot UPSERT a view") | 사용 금지. 추가는 일반 insert, 중복 id 는 UNIQUE 오류(1555)로 드러나게 둔다 |
| `update` 반환 행 수가 항상 0 | 반환값을 쓰지 않는다. 트랜잭션 안에서 먼저 조회해 존재를 확인한다. 반환값 기반인 drift `replace()` 도 쓰지 않는다 |
| 성능: 1,000행 batch 삽입 약 30ms, 전체 조회 6ms | 페이지네이션과 인덱스 없이 시작한다 |

## 설계

### 결정 1: localOnly 테이블로 시작한다

| 비교 | A. 지금부터 synced | **B. localOnly (채택)** |
| --- | --- | --- |
| 1단계 큐 누적 | 모든 쓰기가 `ps_crud` 에 계속 쌓임 | 0 |
| 3단계 전환 시 데이터 | 그대로 유지 | 별도 synced 테이블로 **복사 필요** |
| 첫 연결 시 업로드 | 과거 편집 이력 전체가 `group_id` 없이 올라감. RLS 가 거부하고, 업로더가 이를 처리하지 못하면 뒤의 쓰기도 막힐 수 있음 | 사용자가 그룹을 고른 뒤 현재 상태만 올라감 |
| 문제 해결 비용 | 큐를 비우면 그 쓰기는 업로드되지 않아 앱이 다시 보내야 하고, `ps_updated_rows` 도 함께 관리해야 함 | 트랜잭션 1개 |
| 원칙 "1단계는 동기화 없이" | 큐가 이미 동작해 어긋남 | 맞음 |

PowerSync 공식 문서도 로그인 전 데이터는 localOnly 테이블에 두고, 등록 시 한 트랜잭션에서 synced 테이블로 `INSERT ... SELECT` 후 비우는 방식을 안내한다. 같은 테이블의 localOnly → synced 변경, localOnly 테이블의 제거·이름 변경은 복구할 수 없는 삭제라고 경고한다. [Local-only usage](https://docs.powersync.com/client-sdks/advanced/local-only-usage) (2026-12-22 확인)

**이름을 미리 분리한다.** 1단계 테이블은 `local_shopping_items`, `shopping_items` 는 3단계 synced 테이블용으로 비워 둔다. `viewName` 은 쓰지 않는다. 뷰 이름이 내부 이름과 다르면 drift `watch()` 가 갱신되지 않을 수 있기 때문이다. [Flutter ORM support](https://docs.powersync.com/client-sdks/orms/flutter-orm-support) (2026-12-22 확인)

이후 단계로 넘기는 처리:

| 단계 | 처리 |
| --- | --- |
| 2 | 항목은 계속 `local_shopping_items` 에 둔다. **계정 없이도 앱을 계속 쓸 수 있는지** 결정한다. 허용하면 로컬용과 동기화용 테이블이 장기간 공존하므로 3단계 설계가 달라진다 |
| 3 | ① `shopping_items`(synced, `group_id` 포함)를 **추가**하고 로컬 테이블 정의는 유지 ② 서버에서 그룹 멤버십이 확인된 뒤 "이 기기의 목록을 가져올까요?" 확인 ③ 한 트랜잭션에서 `deleted_at IS NULL` 행만 같은 `id` 로 복사하며 `group_id` 등을 채우고 로컬 테이블을 비움 ④ drift 테이블이 `shopping_items` 를 가리키게 변경 ⑤ 로컬 테이블 정의는 이전이 끝난 뒤의 별도 릴리스에서만 제거. **2단계 결정으로 ④와 ⑤는 하지 않는다:** 계정 없이도 쓰므로 두 테이블이 공존한다([stage-2 결정 2](stage-2.md)) |
| 3 (AC 로 넣을 것) | 복사 전후 행 수 일치, 중간 실패 시 롤백, 두 번 실행해도 중복 0, 업로드 거부 시 큐가 막히지 않음 |

③의 로컬 행 삭제는 동기화 대상이 아닌 테이블의 이전 작업이므로 하드 삭제 금지 규칙의 대상이 아니다.

### 결정 2: 2단계 컬럼은 지금 넣지 않는다

`group_id`, `assignee_id`, `created_by` 는 두지 않는다. 지금은 채울 값이 없어 전부 NULL 이고, 컬럼 추가에 SQL 마이그레이션이 필요 없으며, 3단계에서 새 테이블로 복사할 때 채우면 된다. `created_at` 도 두지 않는다. UUID v7 이 생성 순서를 담고 있어 `id` 로 정렬한다.

### 결정 3: 엔진과 DB 의 위치, 의존 방향

- 엔진 패키지(`powersync`, `sqlite_async`, `drift_sqlite_async`)는 **`lib/sync` 에서만** import 한다.
- `lib/sync` 는 feature 를 모른다. 엔진 중립 타입 `LocalTableSpec` 목록을 인자로 받아 `ps.Schema` 로 바꾼다.
- 테이블 정의(drift `Table` 과 `LocalTableSpec`)는 feature 의 `data/` 에 나란히 둔다.
- `lib/core/db/app_database.dart` 는 각 feature 의 테이블을 모으는 **조립 파일**이다. `core` 에서 feature 를 import 할 수 있는 곳은 이 파일과 이미 화면을 모으는 `core/router/app_router.dart` 둘뿐이다.

```
features/shopping/presentation → domain ← data
data/drift_shopping_repository → core/db/app_database → data/shopping_items_table
                                          └→ sync/local_store (엔진은 이 뒤에)
```

테이블 파일은 `app_database.dart` 를 import 하지 않으므로 파일 단위 순환은 없다.

검토한 대안: 모든 테이블을 `core/db` 에 두면 의존은 단순하지만 feature-first 가 깨진다. feature 별 drift DB 는 여러 feature 에 걸친 트랜잭션이 복잡해진다. drift 정의에서 `ps.Schema` 를 자동 생성하면 이중 관리가 없어지지만 스파이크로 확인하지 않아 채택하지 않았다.

### 폴더 구조

```
lib/
  main.dart, app.dart
  core/
    db/app_database.dart (+ .g.dart)        # drift DB, 테이블·스펙 조립, provider
    db/database_path.dart (+ .g.dart)       # DB 파일 경로 provider (테스트에서 교체)
    ids/id_generator.dart                   # 기존
    no_retry.dart                           # provider 자동 재시도 끄기
    time/clock.dart (+ .g.dart)
    router/                                 # '/' → ShoppingListScreen
  sync/                                     # .gitkeep 제거
    local_table_spec.dart                   # 엔진 중립 테이블 정의
    local_store.dart                        # 엔진 중립 인터페이스
    powersync/powersync_local_store.dart    # 엔진 패키지를 쓰는 유일한 파일
  features/shopping/
    domain/   shopping_item.dart, shopping_item_input.dart, shopping_repository.dart
    data/     shopping_items_table.dart, drift_shopping_repository.dart
    presentation/
      shopping_list_screen.dart, shopping_list_notifier.dart, shopping_messages.dart
      widgets/  add_item_bar.dart, shopping_list_view.dart, shopping_item_tile.dart, edit_item_sheet.dart, status_views.dart
test/                                       # lib/ 미러링
  support/  fake_clock.dart, fake_shopping_repository.dart, test_database.dart
  architecture/import_rules_test.dart
integration_test/app_smoke_test.dart, shopping_flow_test.dart
```

- 제거: `features/home/`, `core/app_info*` 와 각 테스트. `AppInfo` 의 역할(freezed 동작 확인)은 `ShoppingItem` 이 대신한다. `json_serializable` 은 1단계에 쓰는 곳이 없지만 확정 스택이라 의존성은 유지한다.
- `AppRoutes.home`(`/`)은 유지하고 화면만 바꾼다. 하단 탭은 두 번째 기능이 생길 때 추가한다.

### 핵심 클래스·인터페이스 시그니처

```dart
// core/time/clock.dart
abstract interface class Clock {
  DateTime nowUtc(); // UTC, 밀리초로 자름(저장·복원 값이 같고 문자열 길이가 일정)
}
@Riverpod(keepAlive: true) Clock clock(Ref ref);

// sync/local_table_spec.dart
enum LocalColumnType { text, integer, real }
final class LocalTableSpec {
  final String name;
  final Map<String, LocalColumnType> columns; // id 제외(엔진이 자동 추가)
  final bool localOnly;
}

// sync/local_store.dart
abstract interface class LocalStore {
  QueryExecutor get executor; // drift 타입. 엔진 타입은 노출하지 않음
  Future<void> close();
}
// sync/powersync/powersync_local_store.dart
Future<LocalStore> openPowerSyncLocalStore({
  required String path,
  required List<LocalTableSpec> tables,
});

// core/no_retry.dart
Duration? noRetry(int retryCount, Object error); // 항상 null

// core/db/database_path.dart
@Riverpod(keepAlive: true, retry: noRetry)
Future<String> databasePath(Ref ref);

// core/db/app_database.dart
const List<LocalTableSpec> appTableSpecs; // [shoppingItemsSpec]
@DriftDatabase(tables: [ShoppingItems])
class AppDatabase extends _$AppDatabase {
  int get schemaVersion; // 1
  MigrationStrategy get migration; // onCreate/onUpgrade 는 비움
  Future<void> close(); // 여러 번 불러도 한 번만 닫음(엔진은 동시에 두 번 닫으면 오류)
}
@Riverpod(keepAlive: true, retry: noRetry)
Future<AppDatabase> appDatabase(Ref ref); // onDispose 에서 닫음

// features/shopping/domain/shopping_item.dart (freezed)
// ShoppingItem: String id, String name, String? quantity, DateTime? checkedAt, DateTime updatedAt
// 파생 값 bool isChecked == (checkedAt != null)

// features/shopping/domain/shopping_item_input.dart
enum ShoppingInputError { emptyName, nameTooLong, quantityTooLong }
final class ShoppingItemInput { // 검증을 통과해야만 만들어짐
  static const int maxNameLength = 100;
  static const int maxQuantityLength = 20;
  final String name;
  final String? quantity;
  static ShoppingInputError? validate({required String name, String? quantity});
  factory ShoppingItemInput.parse({required String name, String? quantity}); // 위반 시 ArgumentError
}

// features/shopping/domain/shopping_repository.dart
abstract interface class ShoppingRepository {
  Stream<List<ShoppingItem>> watchItems(); // 삭제 제외, 정렬 완료
  Future<String> add(ShoppingItemInput input); // 새 id
  Future<void> edit(String id, ShoppingItemInput input);
  Future<void> setChecked(String id, {required bool checked});
  Future<void> softDelete(Set<String> ids); // 한 트랜잭션
  Future<void> restore(Set<String> ids); // 실행 취소
}
final class ShoppingItemNotFoundException implements Exception {}

// features/shopping/data/drift_shopping_repository.dart
final class DriftShoppingRepository implements ShoppingRepository; // AppDatabase, IdGenerator, Clock 주입
@Riverpod(keepAlive: true, retry: noRetry)
Future<ShoppingRepository> shoppingRepository(Ref ref);

// features/shopping/presentation/shopping_list_notifier.dart
enum ShoppingCommandResult { success, notFound, failed }
@Riverpod(retry: noRetry)
class ShoppingListNotifier extends _$ShoppingListNotifier {
  Stream<List<ShoppingItem>> build();
  Future<ShoppingCommandResult> add(ShoppingItemInput input);
  Future<ShoppingCommandResult> edit(String id, ShoppingItemInput input);
  Future<ShoppingCommandResult> setChecked(String id, {required bool checked});
  Future<ShoppingCommandResult> delete(Set<String> ids);
  Future<ShoppingCommandResult> undoDelete(Set<String> ids);
  void retry(); // DB 를 다시 열고 목록을 다시 구독
}
```

- Riverpod 은 실패한 provider 를 기본으로 최대 10회 자동 재시도한다. 오류 화면이 늦게 뜨지 않도록 DB 경로·DB·Repository·목록 provider 는 끄고 "다시 시도" 버튼으로 대신한다. [Riverpod retry](https://riverpod.dev/docs/concepts2/retry) (2026-12-22 확인)
- `retry()` 가 `appDatabaseProvider` 를 invalidate 하는 것은 수명 주기 제어다. Notifier 는 DB 를 조회하거나 쓰지 않는다.

### 데이터 흐름

- **시작**: 화면이 먼저 뜬다(로딩) → 경로 결정(Application Support 폴더의 `nest.db`) → `LocalStore` 열기 → `AppDatabase` → Repository → watch 첫 값.
- **읽기**: 위젯 → Notifier → `watchItems()` → 로컬 SQLite. 쓰기 결과를 화면 상태에 직접 넣지 않고 watch 로만 갱신한다.
- **쓰기**: 위젯 → `ShoppingItemInput` 검증 → Notifier → Repository 트랜잭션 → watch 갱신. 실패하면 `ShoppingCommandResult` 로 알리고 입력한 글자는 지우지 않는다.
- 로그에는 항목 이름과 수량을 남기지 않는다. 오류 종류와 id 만 남긴다.

### 로컬 스키마·동기화 규칙 변경

테이블 `local_shopping_items` (localOnly, 인덱스 없음). DB 이름은 snake_case, Dart 는 camelCase.

| 컬럼 | 타입 | 필수 | 규칙 |
| --- | --- | --- | --- |
| `id` | TEXT | O | UUID v7, `IdGenerator` |
| `name` | TEXT | O | 앞뒤 공백 제거 후 1~100자 |
| `quantity` | TEXT | - | 앞뒤 공백 제거 후 최대 20자. 빈 값은 NULL |
| `checked_at` | TEXT(UTC) | - | NULL 이면 미완료. 상태와 완료 순서를 한 컬럼에 담아 서로 어긋나지 않는다 |
| `updated_at` | TEXT(UTC) | O | 아래 규칙 |
| `deleted_at` | TEXT(UTC) | - | soft delete |

- **글자 수**는 `TextField.maxLength` 와 같은 grapheme 단위로 센다(`characters` 패키지). [TextField.maxLength](https://api.flutter.dev/flutter/material/TextField/maxLength.html) (2026-12-22 확인)
- **`updated_at` 은 Repository 구현만** 주입된 `Clock` 으로 갱신한다. 한 트랜잭션은 시각 하나를 쓴다. UI, Notifier, SQL 트리거는 건드리지 않는다.
- **변화가 없으면 쓰지 않는다.** 같은 값으로 수정, 이미 체크된 항목 체크, 이미 삭제된 항목 삭제는 `updated_at` 을 바꾸지 않는다. 3단계에서 의미 없는 업로드와 충돌을 막는다.
- 없는 항목 또는 삭제된 항목의 수정·체크는 `ShoppingItemNotFoundException`.
- **조회 조건**: `deleted_at IS NULL AND name IS NOT NULL AND updated_at IS NOT NULL`.
- **정렬**: 미완료 먼저(`id` 내림차순 = 최근 추가가 위), 그다음 완료(`checked_at` 내림차순, 같으면 `id` 내림차순).
- 같은 이름의 항목은 허용한다.
- 충돌 정책 변경 없음(3단계). 삭제된 행은 계속 남고, 정리 정책은 3단계에서 정한다.

### 패키지

| 구분 | 패키지 | 버전 | 비고 |
| --- | --- | --- | --- |
| dependencies | powersync / drift / drift_sqlite_async | 2.6.5 / 2.36.0 / 0.3.1 | 스파이크에서 함께 동작 확인 |
| dependencies | sqlite_async | 0.14.8 | 직접 import 할 때만 선언 |
| dependencies | path_provider / path / characters | 2.1.7 / 1.9.1 / 1.4.1 | [path_provider](https://pub.dev/packages/path_provider), [path](https://pub.dev/packages/path), [characters](https://pub.dev/packages/characters) (2026-12-22 확인) |
| dev_dependencies | drift_dev | 2.36.0 | 스파이크 확인 |

버전 정책은 stage-0 과 같다. Flutter SDK 가 고정하는 버전이 표와 다르면 해석된 버전을 따른다.

### 화면

UI 는 `package:material_ui/material_ui.dart` 를 쓴다.

```
┌──────────────────────────────┐   ┌──────────────────────────────┐
│ 장보기                        │   │ 장보기                        │
├──────────────────────────────┤   ├──────────────────────────────┤
│ [추가할 물건     ][수량 ] (+) │   │ [추가할 물건     ][수량 ] (+) │
├──────────────────────────────┤   │                              │
│ [ ] 우유                 2개  │   │     살 물건이 없어요           │
│ [ ] 삼겹살             500g  │   │     위에서 추가해 보세요       │
│ ── 완료 2 ────────── [비우기] │   └──────────────────────────────┘
│ [x] 계란(취소선)        1판   │       빈 상태
│ [x] 두부(취소선)              │
├──────────────────────────────┤   ┌──────────────────────────────┐
│ 우유 삭제됨       [실행 취소] │   │  목록을 불러오지 못했어요      │
└──────────────────────────────┘   │        [다시 시도]            │
        목록                        └──────────────────────────────┘ 오류

수정 시트(항목을 탭):  이름 [      ]  수량 [    ]   [삭제]  [저장]
```

| 동작 | 규칙 |
| --- | --- |
| 추가 | `+` 또는 키보드 완료. 성공하면 입력칸을 비우고 이름 칸에 포커스를 유지한다. 공백뿐이면 "이름을 입력하세요"를 보이고 저장하지 않는다 |
| 체크 | 체크박스 탭. 완료 구역은 항상 펼쳐 두고 취소선으로 표시한다. 0건이면 구역을 숨긴다 |
| 삭제 | 왼쪽으로 밀기 또는 수정 시트의 삭제 버튼. 확인 창 없이 실행 취소를 제공한다 |
| 비우기 | 화면에 보이는 완료 항목을 한꺼번에 soft delete. 실행 취소로 모두 복원한다 |
| 실행 취소 | SnackBar 4초. 새 삭제가 생기면 이전 SnackBar 를 대체한다. **액션이 있는 SnackBar 는 기본적으로 자동으로 닫히지 않으므로** `persist` 를 직접 지정한다: 평소에는 `false`, 스크린 리더 사용 중에는 `true`(실행 취소가 유일한 복구 수단이므로). [SnackBar.persist](https://api.flutter.dev/flutter/material/SnackBar/persist.html) (2026-12-22 확인) |
| 로딩 / 오류 | 첫 값 전에는 진행 표시, watch·DB 열기 실패는 오류 화면, 쓰기 실패는 "저장하지 못했어요" SnackBar(떠 있던 실행 취소 버튼은 유지). 추가 실패는 입력칸 아래에 표시 |

테스트용 Key: `shopping.screen`, `shopping.input.name`, `shopping.input.quantity`, `shopping.input.add`, `shopping.item.<id>`, `shopping.empty`, `shopping.error`, `shopping.retry`, `shopping.clearChecked`.

### 테스트 방식

- **Repository**: 임시 폴더의 실제 PowerSync/SQLite 파일 + `FakeClock`. `flutter test` 로 실행한다.
- **위젯**: `FakeShoppingRepository` 로 교체한다. `testWidgets` 의 가짜 시간 안에서 실제 DB 비동기 작업을 기다리면 멈출 수 있어 실제 DB 를 쓰지 않는다.
- **E2E**: 실제 DB. `databasePathProvider` 를 임시 경로로 바꿔 앱 데이터와 섞이지 않게 한다.

## 작업 분할

| ID | 작업 | 산출물 | 예상 |
| --- | --- | --- | --- |
| T1 | 패키지 설치, `sync/` 의 스펙·`LocalStore`·PowerSync 구현, 열고 닫기 테스트. **PR 을 먼저 열어 Ubuntu CI 에서 네이티브 로드 확인** | `lib/sync/**`, 테스트 1개 이상 | 3h |
| T2 | `Clock`, DB 경로, 테이블·스펙, `AppDatabase`, 스키마 일치 테스트 | `core/time`, `core/db`, `shopping_items_table.dart` | 3h |
| T3 | domain: `ShoppingItem`, `ShoppingItemInput`, Repository 인터페이스, 검증 테스트 | `features/shopping/domain/**` | 2h |
| T4 | `DriftShoppingRepository` 와 테스트(CRUD, 정렬, 시각, 재시작, NULL 행, 큐 0) | `data/drift_shopping_repository.dart` | 4h |
| T5 | Notifier 와 테스트, Fake Repository | `shopping_list_notifier.dart` | 2h |
| T6 | 목록 화면: 추가, 체크, 로딩·빈·오류 상태. 라우터 교체, `HomeScreen`·`AppInfo` 제거 | 화면, 위젯 테스트 | 4h |
| T7 | 수정 시트, 밀어서 삭제, 비우기, 실행 취소와 위젯 테스트 | `edit_item_sheet.dart` 등 | 4h |
| T8 | import 규칙 테스트, 스모크 갱신, E2E, iOS 시뮬레이터 실행 | `import_rules_test.dart`, `shopping_flow_test.dart` | 3h |
| T9 | 승인된 의존 방향과 테이블 이전 계획을 `architecture.md` 에 반영 (architect) | `docs/architecture.md` | 0.5h |

## 완료 기준 (AC)

| ID | 기준 | 검증 방법(명령·입력) | 기대 결과(수치) |
| --- | --- | --- | --- |
| AC1 | 정적 분석·포맷 | `flutter analyze`, `dart format --output=none --set-exit-if-changed lib test integration_test` | 둘 다 exit 0, 문제 0건 |
| AC2 | 전체 테스트 | `flutter test` | exit 0, 실패 0, 건너뜀 0 |
| AC3 | 코드 생성 재현성 | 커밋 후 `dart run build_runner build`, `git status --porcelain` | 출력 0줄 |
| AC4 | 스키마 일치 | 테스트: `AppDatabase.allTables` 와 `appTableSpecs` 비교, 실제 뷰의 `PRAGMA table_info` 비교 | 테이블·컬럼 이름·타입 차이 0, SQL DEFAULT 사용 0. 컬럼 하나를 뺀 스펙을 넣으면 차이 1건 보고 |
| AC5 | CRUD 와 watch | Repository 테스트: 3개 추가, 1개 수정, 1개 체크, 1개 삭제 | 최종 스트림 값 2건, 필드 값 일치, 스트림 오류 0 |
| AC6 | 재시작 후 유지 | Repository 테스트: 미완료 2, 완료 1, 삭제 1 상태에서 닫고 같은 파일을 다시 열기 | 조회 3건, 모든 필드와 순서가 같음 |
| AC7 | soft delete 와 복원 | 삭제 후 원본 행 조회, `restore` 호출. `grep -rn -e "\.delete(" -e "deleteWhere" -e "deleteAll" -e "DELETE FROM" lib/features/*/data lib/core/db --include='*.dart' --exclude='*.g.dart'` | 삭제 후 조회 0건, 원본 1행 존재, `deleted_at` 이 Clock 값과 같음. 복원 후 조회 1건, 체크 상태 유지. grep 0건 |
| AC8 | `updated_at` | `FakeClock` 을 1분씩 진행하며 추가·수정·체크·삭제·복원, 이어서 변화 없는 수정·체크·삭제 | 앞의 5회는 매번 그 시각과 일치(UTC). 뒤의 3회는 변경 0 |
| AC9 | 없는 항목 | 존재하지 않는 id 와 삭제된 id 로 `edit`, `setChecked` | 4회 모두 `ShoppingItemNotFoundException`, 행 수 변화 0 |
| AC10 | 손상 행 격리 | `name` 이 NULL 인 행 1개와 정상 행 2개를 넣고 watch | 2건 방출, 오류 0 |
| AC11 | 입력 검증 | 이름 `""`, `"   "`, 100자, 101자, 이모지 100개, `" 우유 "` / 수량 20자, 21자, `" "` | 순서대로 거부, 거부, 허용, 거부, 허용, `우유` 로 저장 / 허용, 거부, NULL |
| AC12 | 정렬 | A, B, C 순서로 추가 후 A, B 순서로 체크 | `[C, B, A]` |
| AC13 | 업로드 큐 0 | 쓰기 10회 이상 후 `SELECT count(*) FROM ps_crud` | 0 |
| AC14 | 서버 의존 0 | `grep -rn -e "\.connect(" -e "PowerSyncBackendConnector" -e "http://" -e "https://" -e "fromEnvironment" lib --include='*.dart' --exclude='*.g.dart' --exclude='*.freezed.dart'` | 0건 |
| AC15 | 계층 규칙 | `flutter test test/architecture/import_rules_test.dart` | 위반 0: 엔진 패키지는 `lib/sync` 만, drift 는 `lib/sync`·`lib/core/db`·`features/*/data` 만, `lib/sync` 의 feature import 0, `core` 의 feature import 는 허용한 2개 파일만 |
| AC16 | 위젯: 상태 | 로딩, 0건, 오류를 각각 주입하고 오류에서 `shopping.retry` 탭 | 진행 표시 1개 / `shopping.empty` 1개 / `shopping.error` 1개, 탭 후 정상 목록 |
| AC17 | 위젯: 동작 | 추가, 공백 추가, 체크, 수정, 밀어서 삭제 후 실행 취소, 완료 3건 비우기 후 실행 취소, 쓰기 실패 | 각 결과 표시, 공백 추가의 저장 호출 0회, 비우기 후 완료 0건 → 취소 후 3건, 실패 시 입력 글자 유지, 예외 0. SnackBar 는 5초 뒤 0개 |
| AC18 | 위젯: 많은 항목 | 1,000건 주입 | 생성된 항목 타일 50개 미만, 예외 0 |
| AC19 | iOS E2E | `flutter test integration_test/shopping_flow_test.dart -d <iOS 시뮬레이터 ID>`: 3개 추가 → 1개 체크 → 1개 삭제 → DB 를 닫고 앱 위젯을 다시 생성 | exit 0. 다시 연 뒤 2건, 완료 1건. 실행 중 `HttpOverrides` 로 센 `HttpClient` 생성 0회 |
| AC20 | iOS 실제 재시작 | 시뮬레이터에서 2개 추가 후 `xcrun simctl terminate booted dev.nest.nest` → `xcrun simctl launch booted dev.nest.nest` | 2건 그대로 표시. 전후 화면을 QA 가 확인 |
| AC21 | 스모크 | `flutter test integration_test/app_smoke_test.dart -d <iOS 시뮬레이터 ID>` | exit 0, `shopping.screen` 1개 |
| AC22 | 파일 크기·잔여 코드 | 생성 파일을 뺀 `lib` 의 `*.dart` 를 `wc -l`, `grep -rn -e "HomeScreen" -e "AppInfo" lib test integration_test` | 모두 250줄 이하, 0건 |
| AC23 | CI | PR 의 GitHub Actions | success 1회 (Ubuntu 에서 DB 테스트 포함) |
| AC24 | Android (**조건부**) | Android SDK 설치 후 AC19 와 AC21 을 에뮬레이터에서 실행 | exit 0. 현재 SDK 미설치이므로 **미검증으로 표시하고 1단계 완료를 막지 않는다** |

AC19 의 `HttpClient` 검사는 메인 isolate 의 `dart:io` 사용만 센다. 엔진이 연결하지 않는다는 근거는 AC14 와 함께 본다. 네트워크를 실제로 끊는 확인은 Mac 의 네트워크를 끄는 일이라 사용자가 동의할 때만 한다.

## 리스크·안전

| 리스크 | 영향 | 대응 |
| --- | --- | --- |
| 나중에 `local_shopping_items` 를 synced 로 바꾸거나 정의를 제거 | **사용자 데이터 영구 삭제** | 스펙 파일에 금지 주석을 두고, 3단계는 결정 1의 복사 절차만 사용한다 |
| Ubuntu CI 에서 네이티브 라이브러리 로드 실패 | AC23 실패 | T1 에서 먼저 확인한다. 실패하면 CI 에 필요한 라이브러리 설치를 추가하고 보고한다 |
| drift 통합이 beta | 업데이트 시 동작 변화 | lock 파일 고정, 스파이크에서 본 제약을 AC4·AC5·AC10·AC13 으로 회귀 검사 |
| 밀어서 삭제한 뒤 watch 갱신이 늦어 `Dismissible` 예외 발생 | 화면 오류 | Fake 스트림을 100ms 늦춘 위젯 테스트를 AC17 에 포함한다 |
| NULL 이 아닌 손상(잘못된 날짜 문자열)은 조회 조건으로 못 거름 | watch 오류 | 1단계 쓰기 경로는 Repository 하나뿐이라 수용한다. 서버 데이터가 들어오는 3단계에서 다시 검토한다 |
| 기기 시계가 뒤로 감 | `updated_at` 역전, 최근 추가 순서 어긋남 | 단일 기기라 수용한다. 충돌 판정에 기기 시계를 쓸지는 3단계에서 정한다 |
| PowerSync 의 최소 iOS·Android 버전 미확인 | 빌드 실패 | T1 에서 iOS 최소 버전(15.0)을 올리지 않고 빌드되는지 확인한다. Android(API 24)는 AC24 |
| DB 파일이 암호화되지 않음 | 기기 접근 시 노출 | 앱 샌드박스에 두고 장보기 데이터만 저장한다. 가계부가 들어가는 4단계 전에 암호화를 검토한다 |

## 결정 사항 (열린 질문의 답)

2026-12-22 사용자가 권장안을 모두 승인했다.

| # | 질문 | 채택한 답 | 다르게 정하면 |
| --- | --- | --- | --- |
| Q1 | 1단계 데이터를 로컬 전용 테이블에 두고, 3단계에서 그룹을 고른 뒤 복사해도 되는가 | **예** | synced 로 시작하면 큐 누적과 업로드 거부 처리를 3단계에서 해결해야 한다 |
| Q2 | 장보기 목록은 하나로 충분한가("마트", "약국" 같은 여러 목록 여부) | **하나.** 필요하면 나중에 목록 컬럼을 추가 | 목록 테이블과 관리 화면이 늘어 약 1~1.5일 추가 |
| Q3 | 수량은 자유 텍스트("2개", "500g")로 둘 것인가, 숫자 + 단위로 나눌 것인가 | **자유 텍스트** | 숫자로 하면 +/- 버튼과 합산이 가능하지만 입력이 번거롭다. 나중에 바꾸면 기존 텍스트를 변환하기 어렵다 |
| Q4 | "완료 항목 비우기"를 1단계에 넣을까 | **넣는다**(반복 사용에 필요, 약 1시간) | T7 과 AC17 에서 제외 |
| Q5 | 새 항목을 위에, 완료 항목을 아래 구역에 모을까 | **예** | 정렬 조건과 AC12 만 변경 |
| Q6 | `core` 에서 feature 를 import 할 수 있는 예외 2개(라우터, DB 조립)를 `CLAUDE.md` 에도 명시할까 | **예**(한 줄 추가, 메인 세션이 처리) | `architecture.md` 에만 기록 |
| Q7 | 메모 칸이 필요한가 | **아니오.** 컬럼 추가가 쉬워 나중에 넣어도 됨 | 컬럼 1개와 수정 시트 입력칸 추가 |
| Q8 | Android SDK 를 언제 설치할까 | **2단계 시작 전.** 로그인 링크·초대 링크는 플랫폼별 확인이 필요하다 | 미루면 Android 문제가 한꺼번에 드러날 수 있다 |
