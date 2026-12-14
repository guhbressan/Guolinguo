import 'package:flutter/material.dart';
import 'package:guolinguo/core/app/app_controller.dart';
import 'package:guolinguo/core/localization/app_strings.dart';
import 'package:guolinguo/features/practice/domain/app_language.dart';
import 'package:guolinguo/features/practice/domain/practice_preferences.dart';
import 'package:guolinguo/features/practice/services/lesson_service.dart';
import 'package:guolinguo/features/practice/domain/playback_rate.dart';
import 'package:guolinguo/features/practice/services/voice_service.dart';
import 'package:url_launcher/url_launcher.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pages = PageController();
  final TextEditingController _keyController = TextEditingController();
  final LessonService _lessonService = LessonService();
  late PracticePreferences _value;
  int _step = 0;
  bool _obscure = true, _testing = false, _valid = false, _loaded = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _value = AppScope.of(context).preferences;
      _loaded = true;
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    _keyController.dispose();
    super.dispose();
  }

  String t(String key) => AppText.of(_value.appLanguage, key);

  Future<void> _previewVoice() async {
    final voice = VoiceService(preferences: _value, apiKey: null);
    await voice.initialize();
    final examples = {
      'pt': 'Olá, esta é a voz da sua prática.',
      'en': 'Hello, this is your practice voice.',
      'es': 'Hola, esta es la voz de tu práctica.',
      'fr': 'Bonjour, voici la voix de votre pratique.',
      'it': 'Ciao, questa è la voce della tua pratica.',
      'de': 'Hallo, das ist deine Übungsstimme.',
      'ja': 'こんにちは、これは練習用の音声です。',
      'zh': '你好，这是你的练习语音。',
      'ko': '안녕하세요, 연습 음성입니다.',
      'ar': 'مرحباً، هذا هو صوت التدريب.'
    };
    await voice.speak(examples[_value.studyLanguage.code]!,
        rate: PlaybackRate.normal);
    await voice.dispose();
  }

  Future<void> _test() async {
    setState(() {
      _testing = true;
      _error = null;
      _valid = false;
    });
    final ok = await _lessonService.testApiKey(_keyController.text);
    if (!mounted) return;
    setState(() {
      _testing = false;
      _valid = ok;
      _error = ok ? null : 'Chave inválida ou sem conexão.';
    });
  }

  Future<void> _finish() async {
    if (!_valid) return;
    await AppScope.of(context).completeOnboarding(_value, _keyController.text);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
            child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(children: [
            Row(children: [
              Image.asset('assets/branding/guolinguo_icon.png', width: 42),
              const SizedBox(width: 10),
              const Text('Guolinguo',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
              const Spacer(),
              Text(_step == 0 ? t('step1') : t('step2'),
                  style: const TextStyle(
                      color: Color(0xFF5B5CE2), fontWeight: FontWeight.w700))
            ]),
            const SizedBox(height: 10),
            LinearProgressIndicator(
                value: _step == 0 ? 0.5 : 1.0,
                borderRadius: BorderRadius.circular(8)),
            const SizedBox(height: 18),
            Expanded(
                child: PageView(
                    controller: _pages,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [_languageStep(), _keyStep()])),
          ]),
        )),
      );

  Widget _languageStep() => Column(children: [
        Text(t('setupTitle'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 5),
        Text(t('setupHint')),
        const SizedBox(height: 20),
        _languageDropdown(
            t('appLanguage'),
            _value.appLanguage,
            (language) => setState(
                () => _value = _value.copyWith(appLanguage: language))),
        const SizedBox(height: 12),
        _languageDropdown(
            t('studyLanguage'),
            _value.studyLanguage,
            (language) => setState(() => _value =
                _value.copyWith(studyLanguage: language, clearVoice: true))),
        const SizedBox(height: 7),
        Row(children: [
          const Icon(Icons.info_outline, size: 17),
          const SizedBox(width: 6),
          Expanded(
              child: Text(t('sameAllowed'),
                  style: Theme.of(context).textTheme.bodySmall)),
        ]),
        const SizedBox(height: 8),
        Text(t('languageHint'), style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 14),
        Card(
            child: ListTile(
                leading:
                    const CircleAvatar(child: Icon(Icons.volume_up_rounded)),
                title: Text(t('voice')),
                subtitle: Text(
                    '${_value.studyLanguage.displayName} • ${t('automatic')}'),
                trailing: IconButton(
                    onPressed: _previewVoice,
                    icon: const Icon(Icons.play_circle_fill_rounded)))),
        const Spacer(),
        SizedBox(
            width: double.infinity,
            child: FilledButton(
                onPressed: () {
                  setState(() => _step = 1);
                  _pages.nextPage(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOut);
                },
                child: Text(t('continue')))),
      ]);

  Widget _keyStep() => Column(children: [
        Text(t('connectTitle'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 8),
        Text(t('keyProtected'), textAlign: TextAlign.center),
        const SizedBox(height: 24),
        TextField(
            controller: _keyController,
            obscureText: _obscure,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (_) {
              if (_valid) setState(() => _valid = false);
            },
            decoration: InputDecoration(
                labelText: t('apiKey'),
                hintText: 'gsk_••••••••••••••••',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(_obscure
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded)))),
        if (_error != null)
          Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: const TextStyle(color: Colors.red))),
        const SizedBox(height: 14),
        SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
                onPressed: _testing ? null : _test,
                icon: _testing
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(_valid ? Icons.check_circle : Icons.wifi_tethering),
                label: Text(_valid
                    ? 'Conexão realizada com sucesso'
                    : t('testConnection')))),
        TextButton.icon(
            onPressed: () => launchUrl(
                Uri.parse('https://console.groq.com/keys'),
                mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.open_in_new),
            label: Text(t('createKey'))),
        const Spacer(),
        SizedBox(
            width: double.infinity,
            child: FilledButton(
                onPressed: _valid ? _finish : null, child: Text(t('start')))),
      ]);

  Widget _languageDropdown(String label, AppLanguage value,
          ValueChanged<AppLanguage> onChanged) =>
      DropdownButtonFormField<AppLanguage>(
          initialValue: value,
          decoration: InputDecoration(
              labelText: label, border: const OutlineInputBorder()),
          items: [
            for (final language in AppLanguage.values)
              DropdownMenuItem(
                  value: language,
                  child: Text(
                      '${language.flag} ${language.nativeName} — ${language.code.toUpperCase()}'))
          ],
          onChanged: (value) {
            if (value != null) onChanged(value);
          });
}
