import 'package:drift/drift.dart';
import 'package:nest/sync/local_table_spec.dart';

/// 그룹의 지출과 송금. 서버의 `ledger_entries` 와 같다.
///
/// 엔진이 뷰로 만들기 때문에 SQL 기본값과 NOT NULL 이 동작하지 않는다.
/// Repository 가 모든 값을 채운다.
@DataClassName('LedgerEntryRow')
class LedgerEntries extends Table {
  @override
  String get tableName => 'ledger_entries';

  TextColumn get id => text()();
  TextColumn get groupId => text()();
  TextColumn get kind => text()();
  IntColumn get amount => integer()();
  TextColumn get title => text().nullable()();
  TextColumn get category => text().nullable()();
  TextColumn get spentOn => text()();
  TextColumn get paidBy => text()();

  /// `{"<사용자 id>": 원}`
  TextColumn get shares => text()();
  TextColumn get revision => text()();
  TextColumn get createdBy => text()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 그룹에서 나간 사람과 나갈 때의 이름. 앱은 읽기만 한다.
@DataClassName('FormerMemberRow')
class FormerMembers extends Table {
  @override
  String get tableName => 'former_members';

  TextColumn get id => text()();
  TextColumn get groupId => text()();
  TextColumn get userId => text()();
  TextColumn get name => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 계정마다 마지막에 본 가계부. 로그아웃하면 다른 `cache_*` 와 함께 지워진다.
@DataClassName('CurrentLedgerRow')
class CurrentLedgers extends Table {
  @override
  String get tableName => 'cache_current_ledger';

  /// 계정 id.
  TextColumn get id => text()();
  TextColumn get groupId => text().nullable()();

  /// 보던 그룹이 사라졌다.
  BoolColumn get isLost => boolean()();

  @override
  Set<Column> get primaryKey => {id};
}

const ledgerEntriesSpec = LocalTableSpec(
  name: 'ledger_entries',
  columns: {
    'group_id': LocalColumnType.text,
    'kind': LocalColumnType.text,
    'amount': LocalColumnType.integer,
    'title': LocalColumnType.text,
    'category': LocalColumnType.text,
    'spent_on': LocalColumnType.text,
    'paid_by': LocalColumnType.text,
    'shares': LocalColumnType.text,
    'revision': LocalColumnType.text,
    'created_by': LocalColumnType.text,
    'updated_at': LocalColumnType.text,
    'deleted_at': LocalColumnType.text,
  },
  localOnly: false,
  uploadFunction: 'apply_ledger_changes',
  // 내가 본 뒤에 다른 사람이 금액을 고쳤는지 서버가 판단하는 데 쓴다.
  trackedPrevious: ['revision'],
);

const formerMembersSpec = LocalTableSpec(
  name: 'former_members',
  columns: {
    'group_id': LocalColumnType.text,
    'user_id': LocalColumnType.text,
    'name': LocalColumnType.text,
  },
  localOnly: false,
);

const currentLedgersSpec = LocalTableSpec(
  name: 'cache_current_ledger',
  columns: {
    'group_id': LocalColumnType.text,
    'is_lost': LocalColumnType.integer,
  },
  localOnly: true,
);
