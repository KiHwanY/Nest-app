import 'package:freezed_annotation/freezed_annotation.dart';

part 'app_info.freezed.dart';
part 'app_info.g.dart';

@freezed
abstract class AppInfo with _$AppInfo {
  const factory({required String name, required String version}) = _AppInfo;

  factory fromJson(Map<String, Object?> json) => _$AppInfoFromJson(json);
}
