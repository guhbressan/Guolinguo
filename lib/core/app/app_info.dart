/// Identifies the running build. Keep [version] in sync with `pubspec.yaml`
/// and give each build a short [codename] so an installed APK can be told
/// apart from the previous ones at a glance.
abstract final class AppInfo {
  static const String version = '0.4.6';
  static const String codename = 'Voz Automática';
  static const String label = 'Versão $version — $codename';
}
