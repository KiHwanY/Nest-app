import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/app.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/db/database_path.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../test_backend/support/backend.dart';
import 'pump_until.dart';

Finder byName(String value) => find.byKey(Key(value));

/// QA 검사에서 앱을 열고 닫는다. 닫으면 Supabase 도 정리해 재시작을 흉내 낸다.
extension AccountApp on WidgetTester {
  Future<ProviderContainer> openApp(
    Directory directory, {
    List<Override> overrides = const [],
  }) async {
    final container = ProviderContainer(
      overrides: [
        databasePathProvider.overrideWith(
          (ref) async => '${directory.path}/nest.db',
        ),
        ...overrides,
      ],
    );
    await pumpWidget(
      UncontrolledProviderScope(
        key: UniqueKey(),
        container: container,
        child: const NestApp(),
      ),
    );
    await pumpUntilFound(byName('shopping.input.name'));
    return container;
  }

  Future<void> closeApp(ProviderContainer container) async {
    final database = await container.read(appDatabaseProvider.future);
    await pumpWidget(const SizedBox());
    container.dispose();
    await database.close().timeout(const Duration(seconds: 5));
    if (Supabase.instance.isInitialized) await Supabase.instance.dispose();
  }

  Future<void> tapWhenFound(String name) async {
    await pumpUntilFound(byName(name));
    await ensureVisible(byName(name));
    await pump();
    await tap(byName(name));
  }

  /// 로그인한 상태의 장보기 화면에서 계정 화면으로 간다.
  Future<void> openAccount() async {
    await tapWhenFound('shopping.openGroups');
    await tapWhenFound('groups.openAccount');
    await pumpUntilFound(byName('account.name'));
  }

  /// 로그인 화면에서 메일 코드로 로그인하고 이름을 저장한다.
  Future<String> signInThroughUi({
    String name = '엄마',
    String destination = 'groups.screen',
  }) async {
    Future<void> submit(String field, String text) async {
      await enterText(byName(field), text);
      await pumpAndSettle();
      await ensureVisible(byName('auth.submit'));
      await pump();
      await tap(byName('auth.submit'));
    }

    final email = newEmail();
    await pumpUntilFound(byName('auth.email'));
    await submit('auth.email', email);
    await pumpUntilFound(byName('auth.code'));
    await submit('auth.code', (await readMail(email)).code);
    await pumpUntilFound(byName('auth.displayName'));
    await submit('auth.displayName', name);
    await pumpUntilFound(byName(destination));
    return email;
  }
}
