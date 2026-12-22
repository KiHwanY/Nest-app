import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _enginePackages = ['powersync', 'sqlite_async', 'drift_sqlite_async'];
const _coreFilesImportingFeatures = {
  'lib/core/db/app_database.dart',
  'lib/core/router/app_router.dart',
};

void main() {
  test('lib 의 모든 파일이 계층 규칙을 지킨다', () {
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where(
          (file) =>
              file.path.endsWith('.dart') &&
              !file.path.endsWith('.g.dart') &&
              !file.path.endsWith('.freezed.dart'),
        );

    expect(files, isNotEmpty);
    expect([
      for (final file in files)
        ..._violations(file.path, file.readAsStringSync()),
    ], isEmpty);
  });

  test('규칙을 어긴 import 를 찾아낸다', () {
    const cases = {
      'lib/features/a/data/x.dart': 'package:powersync/powersync.dart',
      'lib/features/a/presentation/x.dart': 'package:drift/drift.dart',
      'lib/sync/x.dart': 'package:nest/features/a/domain/a.dart',
      'lib/core/x.dart': 'package:nest/features/a/domain/a.dart',
      'lib/features/a/domain/x.dart': 'package:nest/features/b/data/b.dart',
      'lib/features/a/presentation/y.dart':
          'package:supabase_flutter/supabase_flutter.dart',
      'lib/features/a/data/y.dart':
          'package:flutter_secure_storage/flutter_secure_storage.dart',
    };

    for (final MapEntry(key: path, value: import) in cases.entries) {
      expect(_violations(path, "import '$import';"), hasLength(1));
    }
  });
}

List<String> _violations(String path, String source) {
  final imports = RegExp(
    r'''^(?:import|export)\s+['"]package:([^'"]+)['"]''',
    multiLine: true,
  ).allMatches(source).map((match) => match.group(1)!);
  return [
    for (final import in imports)
      if (!_isAllowed(path, import)) '$path → $import',
  ];
}

bool _isAllowed(String path, String import) {
  final package = import.split('/').first;
  if (_enginePackages.contains(package)) return path.startsWith('lib/sync/');
  if (package == 'flutter_secure_storage') {
    return path.startsWith('lib/core/backend/');
  }
  if (package == 'supabase_flutter') {
    return path.startsWith('lib/core/backend/') ||
        RegExp('^lib/features/[^/]+/data/').hasMatch(path);
  }
  if (package == 'drift') {
    return path.startsWith('lib/sync/') ||
        path.startsWith('lib/core/db/') ||
        RegExp('^lib/features/[^/]+/data/').hasMatch(path);
  }

  final target = RegExp('^nest/features/([^/]+)/([^/]+)/').firstMatch(import);
  if (target == null) return true;
  if (path.startsWith('lib/sync/')) return false;
  if (path.startsWith('lib/core/')) {
    return _coreFilesImportingFeatures.contains(path);
  }
  final isSameFeature = path.startsWith('lib/features/${target.group(1)}/');
  return isSameFeature || target.group(2) == 'domain';
}
