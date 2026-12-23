import 'package:nest/sync/local_table_spec.dart';

/// 동기화 계층의 기기 상태. `lib/sync` 만 읽고 쓴다.
const List<LocalTableSpec> syncTableSpecs = [syncOwnerSpec, syncRejectionsSpec];

/// 행이 최대 1개다. 동기화 데이터가 누구 것인지 적어 두어, 앱이 어느 시점에
/// 꺼져도 다른 계정의 변경을 내 이름으로 보내지 않게 한다.
const syncOwnerSpec = LocalTableSpec(
  name: 'sync_owner',
  columns: {
    'account_id': LocalColumnType.text,
    'is_suspended': LocalColumnType.integer,
  },
  localOnly: true,
);

/// 계정과 항목마다 1행. id 는 [syncRejectionId] 다.
const syncRejectionsSpec = LocalTableSpec(
  name: 'sync_rejections',
  columns: {
    'account_id': LocalColumnType.text,
    'record_id': LocalColumnType.text,
    'table_name': LocalColumnType.text,
    'kind': LocalColumnType.text,
    'reason': LocalColumnType.text,
    'data': LocalColumnType.text,
  },
  localOnly: true,
);

/// 같은 휴대폰의 두 계정이 같은 항목을 거부당해도 서로 덮지 않는다.
String syncRejectionId(String accountId, String recordId) =>
    '$accountId/$recordId';
