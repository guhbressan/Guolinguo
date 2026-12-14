enum AppLanguage {
  portuguese('pt', 'pt-BR', 'Português', '🇧🇷'),
  english('en', 'en-US', 'English', '🇺🇸'),
  spanish('es', 'es-ES', 'Español', '🇪🇸'),
  french('fr', 'fr-FR', 'Français', '🇫🇷'),
  italian('it', 'it-IT', 'Italiano', '🇮🇹'),
  german('de', 'de-DE', 'Deutsch', '🇩🇪'),
  japanese('ja', 'ja-JP', '日本語', '🇯🇵'),
  mandarin('zh', 'zh-CN', '中文', '🇨🇳'),
  korean('ko', 'ko-KR', '한국어', '🇰🇷'),
  arabic('ar', 'ar-SA', 'العربية', '🌐');

  const AppLanguage(this.code, this.localeId, this.nativeName, this.flag);
  final String code;
  final String localeId;
  final String nativeName;
  final String flag;
  bool get isRtl => this == AppLanguage.arabic;
  String get displayName => '$flag $nativeName';

  static AppLanguage fromCode(String? value,
      {AppLanguage fallback = AppLanguage.portuguese}) {
    return AppLanguage.values
            .where((language) => language.code == value)
            .firstOrNull ??
        fallback;
  }
}

enum Difficulty {
  beginner('beginner'),
  intermediate('intermediate'),
  advanced('advanced');

  const Difficulty(this.apiValue);
  final String apiValue;
  static Difficulty fromValue(String? value) =>
      Difficulty.values.where((item) => item.apiValue == value).firstOrNull ??
      Difficulty.advanced;
}

enum SentenceSize {
  small('small', 4, 7),
  medium('medium', 8, 12),
  large('large', 13, 18);

  const SentenceSize(this.apiValue, this.minimumWords, this.maximumWords);
  final String apiValue;
  final int minimumWords;
  final int maximumWords;
  static SentenceSize fromValue(String? value) =>
      SentenceSize.values.where((item) => item.apiValue == value).firstOrNull ??
      SentenceSize.medium;
}

enum VoiceProvider { device, groq }

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
