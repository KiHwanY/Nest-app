import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/app.dart';

void main() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Black Han Sans',
    ], await rootBundle.loadString('assets/fonts/BlackHanSans-OFL.txt'));
  });
  runApp(const ProviderScope(child: NestApp()));
}
