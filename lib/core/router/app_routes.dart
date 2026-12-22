abstract final class AppRoutes {
  static const String home = '/';
  static const groups = '/groups';
  static const account = '$groups/account';

  static String group(String id) => '$groups/$id';
}
