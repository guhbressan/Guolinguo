import 'package:flutter/material.dart';
import 'package:guolinguo/features/practice/presentation/placement_screen.dart';
import 'package:guolinguo/core/app/app_controller.dart';
import 'package:guolinguo/core/app/app_info.dart';
import 'package:guolinguo/core/localization/app_strings.dart';
import 'package:guolinguo/core/theme/app_theme.dart';
import 'package:guolinguo/features/practice/domain/app_language.dart';
import 'package:guolinguo/features/practice/domain/practice_preferences.dart';
import 'package:guolinguo/features/practice/services/lesson_service.dart';
import 'package:guolinguo/features/practice/domain/playback_rate.dart';
import 'package:guolinguo/features/practice/services/voice_service.dart';
import 'package:url_launcher/url_launcher.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late PracticePreferences _value;
  bool _loaded = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _value = AppScope.of(context).preferences;
      _loaded = true;
    }
  }

  String t(String key) => AppText.of(_value.appLanguage, key);
  Future<void> _save() {
    return AppScope.of(context).savePreferences(_value);
  }

  Future<void> _chooseVoice() async {
    final controller = AppScope.of(context);
    final service = VoiceService(
      preferences: _value,
      apiKey: controller.apiKey,
    );
    await service.initialize();
    final voices = await service.availableVoices();
    if (!mounted) {
      await service.dispose();
      return;
    }

    final selected = await showModalBottomSheet<VoiceChoice>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * .72,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        t('voice'),
                        style: Theme.of(sheetContext).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.auto_awesome),
                title: Text(t('automatic')),
                onTap: () => Navigator.pop(
                  sheetContext,
                  const VoiceChoice(
                    name: '',
                    locale: '',
                    provider: VoiceProvider.device,
                    label: 'automatic',
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: voices.length,
                  itemBuilder: (_, index) {
                    final voice = voices[index];
                    return ListTile(
                      leading: Icon(
                        voice.provider == VoiceProvider.groq
                            ? Icons.cloud_outlined
                            : Icons.phone_android,
                      ),
                      title: Text(voice.displayLabel),
                      subtitle: Text(
                        voice.provider == VoiceProvider.groq
                            ? t('groqVoices')
                            : t('deviceVoices'),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.play_circle_fill_rounded),
                        onPressed: () =>
                            _previewVoice(voice, controller.apiKey),
                      ),
                      onTap: () => Navigator.pop(sheetContext, voice),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await service.dispose();
    if (selected == null || !mounted) return;
    setState(() {
      _value = selected.name.isEmpty
          ? _value.copyWith(
              voiceProvider: VoiceProvider.device,
              clearVoice: true,
            )
          : _value.copyWith(
              voiceProvider: selected.provider,
              voiceName: selected.name,
              voiceLocale: selected.locale,
            );
    });
  }

  Future<void> _previewVoice(VoiceChoice voice, String? apiKey) async {
    final preview = _value.copyWith(
      voiceProvider: voice.provider,
      voiceName: voice.name,
      voiceLocale: voice.locale,
    );
    final player = VoiceService(preferences: preview, apiKey: apiKey);
    await player.initialize();
    await player.speak(_voiceSample(_value.studyLanguage),
        rate: _value.playbackRate);
    await player.dispose();
  }

  Future<void> _apiDialog() async {
    await showDialog(context: context, builder: (_) => const _ApiKeyDialog());
    if (mounted) setState(() {});
  }

  Future<void> _reset() async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: Text(t('factoryReset')),
                content: Text('${t('resetNote')} ${t('resetKeyNote')}'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(t('cancel'))),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(t('factoryReset')))
                ]));
    if (ok == true && mounted) {
      await AppScope.of(context).factoryReset();
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    return Scaffold(
        appBar: AppBar(title: Text(t('settings'))),
        body: DecoratedBox(
            decoration: AppTheme.scaffoldGradient,
            child: Column(children: [
              // Pinned above the list so saving never requires scrolling to the end.
              Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 4),
                  child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                          onPressed: () async {
                            await _save();
                            if (context.mounted) Navigator.pop(context);
                          },
                          icon: const Icon(Icons.check_rounded),
                          label: Text(t('save'))))),
              Expanded(
                  child: ListView(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                      children: [
                    ListTile(
                        leading: const Icon(Icons.assignment_outlined),
                        title: Text(t('placement')),
                        onTap: () async {
                          await _save();
                          if (!context.mounted) return;
                          await Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const PlacementScreen()));
                          if (context.mounted)
                            setState(() =>
                                _value = AppScope.of(context).preferences);
                        }),
                    _section(children: [
                      _languageDropdown(
                          t('appLanguage'),
                          _value.appLanguage,
                          (language) => setState(() =>
                              _value = _value.copyWith(appLanguage: language))),
                      const SizedBox(height: 10),
                      _languageDropdown(
                          t('studyLanguage'),
                          _value.studyLanguage,
                          (language) => setState(() => _value = _value.copyWith(
                              studyLanguage: language, clearVoice: true))),
                      const SizedBox(height: 6),
                      Text(t('sameAllowed'),
                          style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 8),
                      Text(t('languageHint'),
                          style: Theme.of(context).textTheme.bodySmall)
                    ]),
                    _section(children: [
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const CircleAvatar(
                              child: Icon(Icons.volume_up_rounded)),
                          title: Text(t('voice')),
                          subtitle: Text(_value.voiceName == null
                              ? t('automatic')
                              : '${_value.voiceProvider == VoiceProvider.groq ? 'Groq' : 'Android'} • ${_value.voiceName}'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: _chooseVoice)
                    ]),
                    _label(t('playbackSpeed')),
                    SegmentedButton<PlaybackRate>(
                        segments: [
                          for (final rate in PlaybackRate.values)
                            ButtonSegment(
                                value: rate, label: Text(t(rate.labelKey)))
                        ],
                        selected: {
                          _value.playbackRate
                        },
                        showSelectedIcon: false,
                        onSelectionChanged: (set) => setState(() =>
                            _value = _value.copyWith(playbackRate: set.first))),
                    _label(t('format')),
                    SegmentedButton<DialogueMode>(
                        segments: [
                          ButtonSegment(
                              value: DialogueMode.continuous,
                              label: Text(t('continuous'))),
                          ButtonSegment(
                              value: DialogueMode.independent,
                              label: Text(t('independent')))
                        ],
                        selected: {
                          _value.dialogueMode
                        },
                        showSelectedIcon: false,
                        onSelectionChanged: (set) => setState(() =>
                            _value = _value.copyWith(dialogueMode: set.first))),
                    _label(t('dialogues')),
                    Row(children: [
                      for (final count
                          in PracticePreferences.allowedDialogueCounts)
                        Expanded(
                            child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 3),
                                child: ChoiceChip(
                                    label: SizedBox(
                                        width: double.infinity,
                                        child: Text('$count',
                                            textAlign: TextAlign.center)),
                                    selected: _value.dialogueCount == count,
                                    onSelected: (_) => setState(() => _value =
                                        _value.copyWith(
                                            dialogueCount: count)))))
                    ]),
                    _label(t('difficulty')),
                    SegmentedButton<Difficulty>(
                        segments: [
                          ButtonSegment(
                              value: Difficulty.beginner,
                              label: Text(t('beginner'))),
                          ButtonSegment(
                              value: Difficulty.intermediate,
                              label: Text(t('intermediate'))),
                          ButtonSegment(
                              value: Difficulty.advanced,
                              label: Text(t('advanced')))
                        ],
                        selected: {
                          _value.difficulty
                        },
                        showSelectedIcon: false,
                        onSelectionChanged: (set) => setState(() =>
                            _value = _value.copyWith(difficulty: set.first))),
                    _label(t('sentences')),
                    Row(children: [
                      for (final size in SentenceSize.values)
                        Expanded(
                            child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 3),
                                child: ChoiceChip(
                                    label: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(t(size.apiValue)),
                                          Text(
                                              '${size.minimumWords}–${size.maximumWords}',
                                              style:
                                                  const TextStyle(fontSize: 11))
                                        ]),
                                    selected: _value.sentenceSize == size,
                                    onSelected: (_) => setState(() => _value =
                                        _value.copyWith(sentenceSize: size)))))
                    ]),
                    const SizedBox(height: 14),
                    _section(children: [
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.circle,
                              color: controller.hasApiKey
                                  ? AppColors.accent
                                  : AppColors.warning,
                              size: 14),
                          title: Text(controller.hasApiKey
                              ? '${t('connected')} • ${controller.maskedApiKey}'
                              : t('notConfigured')),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: _apiDialog)
                    ]),
                    const SizedBox(height: 8),
                    OutlinedButton(
                        style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.danger,
                            side: const BorderSide(color: AppColors.danger)),
                        onPressed: _reset,
                        child: Text(t('factoryReset'))),
                    const SizedBox(height: 5),
                    Text(t('resetNote'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 14),
                    // TODO: when the privacy policy has a public HTTPS URL,
                    // add a link here and on the onboarding screen
                    // (see /workspace/guolinguo/privacy-policy.md).
                    Text(AppInfo.label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.mutedInk,
                            fontWeight: FontWeight.w600)),
                  ]))
            ])));
  }

  Widget _section({required List<Widget> children}) => Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.card(radius: 18),
      child: Column(children: children));
  Widget _label(String value) => Padding(
      padding: const EdgeInsets.fromLTRB(3, 10, 3, 7),
      child: Text(value, style: const TextStyle(fontWeight: FontWeight.w800)));
  Widget _languageDropdown(
          String label, AppLanguage value, ValueChanged<AppLanguage> changed) =>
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
            if (value != null) changed(value);
          });
  String _voiceSample(AppLanguage language) => {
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
      }[language.code]!;
}

class _ApiKeyDialog extends StatefulWidget {
  const _ApiKeyDialog();
  @override
  State<_ApiKeyDialog> createState() => _ApiKeyDialogState();
}

class _ApiKeyDialogState extends State<_ApiKeyDialog> {
  final _controller = TextEditingController();
  final _service = LessonService();
  bool _obscure = true, _testing = false, _valid = false;
  String? _error;
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    setState(() {
      _testing = true;
      _valid = false;
      _error = null;
    });
    final ok = await _service.testApiKey(_controller.text);
    if (mounted)
      setState(() {
        _testing = false;
        _valid = ok;
        _error = ok ? null : 'Chave inválida ou sem conexão.';
      });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final language = app.preferences.appLanguage;
    String t(String key) => AppText.of(language, key);
    return AlertDialog(
        title: Text(t('groqConnection')),
        content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (app.hasApiKey)
            ListTile(
                contentPadding: EdgeInsets.zero,
                leading:
                    const Icon(Icons.check_circle, color: AppColors.accent),
                title: Text('${t('connected')} • ${app.maskedApiKey}')),
          TextField(
              controller: _controller,
              obscureText: _obscure,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: (_) {
                if (_valid) setState(() => _valid = false);
              },
              decoration: InputDecoration(
                  labelText: t('apiKey'),
                  hintText: 'gsk_••••••••••••',
                  suffixIcon: IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(_obscure
                          ? Icons.visibility
                          : Icons.visibility_off)))),
          if (_error != null)
            Text(_error!, style: const TextStyle(color: Colors.red)),
          const SizedBox(height: 8),
          SizedBox(
              width: double.infinity,
              child: FilledButton(
                  onPressed: _testing ? null : _test,
                  child: Text(_valid
                      ? 'Conexão realizada com sucesso'
                      : t('testConnection')))),
          TextButton.icon(
              onPressed: () => launchUrl(
                  Uri.parse('https://console.groq.com/keys'),
                  mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.open_in_new),
              label: Text(t('createKey')))
        ])),
        actions: [
          if (app.hasApiKey)
            TextButton(
                onPressed: () async {
                  await app.removeApiKey();
                  if (context.mounted) Navigator.pop(context);
                },
                child: Text(t('removeKey'),
                    style: const TextStyle(color: AppColors.danger))),
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t('cancel'))),
          FilledButton(
              onPressed: _valid
                  ? () async {
                      await app.saveApiKey(_controller.text);
                      if (context.mounted) Navigator.pop(context);
                    }
                  : null,
              child: Text(t('saveContinue')))
        ]);
  }
}
