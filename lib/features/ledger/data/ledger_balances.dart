import 'package:drift/drift.dart';
import 'package:nest/core/db/app_database.dart';

/// 사람마다 낸 돈의 합에서 몫의 합을 뺀 값. 기간 제한 없이 모든 지출과 송금을
/// 더한다. 0 인 사람은 빠진다.
///
/// 이 버전이 모르는 종류의 기록도 더한다. 목록에는 없어도 오간 돈은 맞아야 한다.
Stream<Map<String, int>> watchLedgerBalances(
  AppDatabase database,
  String groupId,
) => database
    .customSelect(
      '''
WITH live AS (
  SELECT paid_by, amount, shares FROM ledger_entries
  WHERE group_id = ? AND deleted_at IS NULL
    -- 받다 만 행을 한쪽만 더하면 합이 0 이 되지 않는다.
    AND paid_by IS NOT NULL AND amount IS NOT NULL
    AND CASE WHEN json_valid(shares) THEN json_type(shares) = 'object' END
)
SELECT person, SUM(won) AS balance FROM (
  SELECT paid_by AS person, amount AS won FROM live
  UNION ALL
  SELECT share.key, -share.value FROM live, json_each(live.shares) AS share
)
GROUP BY person HAVING SUM(won) <> 0''',
      variables: [Variable(groupId)],
      readsFrom: {database.ledgerEntries},
    )
    .watch()
    .map(
      (rows) => {
        for (final row in rows)
          row.read<String>('person'): row.read<int>('balance'),
      },
    );
