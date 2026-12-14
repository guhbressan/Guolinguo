import 'package:flutter/material.dart';
import 'package:guolinguo/core/app/app_controller.dart';
import 'package:guolinguo/core/localization/app_strings.dart';
import 'package:guolinguo/features/practice/domain/placement.dart';
import 'package:guolinguo/features/practice/domain/placement_data.dart';
import 'package:guolinguo/features/practice/services/recording_service.dart';
import 'package:guolinguo/features/practice/services/voice_service.dart';
import 'package:guolinguo/features/practice/services/whisper_service.dart';

class PlacementScreen extends StatefulWidget {
  const PlacementScreen({super.key, this.firstRun = false});
  final bool firstRun;
  @override
  State<PlacementScreen> createState() => _PlacementScreenState();
}

class _PlacementScreenState extends State<PlacementScreen> {
  final selected = <int>{};
  final recording = RecordingService();
  final scores = <int>[];
  VoiceService? voice;
  int step = 0;
  bool busy = false, active = false, error = false;
  int get vocabulary => estimateVocabulary(List.generate(
      5,
      (i) =>
          ((selected.contains(i * 2) ? 1 : 0) +
              (selected.contains(i * 2 + 1) ? 1 : 0)) /
          2));
  @override
  void dispose() {
    recording.dispose();
    voice?.dispose();
    super.dispose();
  }

  Future<void> finish({bool saveLevel = true}) async {
    final c = AppScope.of(context);
    await c.savePreferences(c.preferences.copyWith(
        placementOffered: true,
        difficulty: saveLevel
            ? placementLevel(vocabulary, scores)
            : c.preferences.difficulty));
    if (mounted && !widget.firstRun) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context), prefs = c.preferences;
    String t(String key) => AppText.of(prefs.appLanguage, key);
    final words = placementWords[prefs.studyLanguage]!;
    final sentences = placementSentences[prefs.studyLanguage]!;
    return Scaffold(
        appBar: AppBar(title: Text(t('placement'))),
        body: SafeArea(
            child: ListView(padding: const EdgeInsets.all(20), children: [
          if (step == 0) ...[
            Text(t('placementIntro')),
            for (var i = 0; i < words.length; i++)
              CheckboxListTile(
                  value: selected.contains(i),
                  title: Text(words[i]),
                  subtitle: Text('≤ ${placementBands[i ~/ 2]}'),
                  onChanged: (v) => setState(() {
                        if (v == true) {
                          selected.add(i);
                        } else {
                          selected.remove(i);
                        }
                      })),
            FilledButton(
                onPressed: () => setState(() => step = 1),
                child: Text(t('placementContinue'))),
            TextButton(
                onPressed: () => finish(saveLevel: false),
                child: Text(t('placementSkip'))),
          ] else if (step <= 3) ...[
            Text(t('placementSpeech')),
            Text('$step / 3', style: Theme.of(context).textTheme.titleLarge),
            Text(sentences[step - 1],
                style: Theme.of(context).textTheme.headlineSmall),
            if (error) Text(t('placementError')),
            if (busy) const Center(child: CircularProgressIndicator()),
            TextButton(
                onPressed: busy || active
                    ? null
                    : () async {
                        try {
                          voice ??= VoiceService(
                              preferences: prefs, apiKey: c.apiKey);
                          await voice!.initialize();
                          await voice!.speak(sentences[step - 1],
                              rate: prefs.playbackRate);
                        } catch (_) {
                          if (mounted) setState(() => error = true);
                        }
                      },
                child: Text(t('placementListen'))),
            FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (!active) {
                          final ok = await recording.start();
                          if (mounted)
                            setState(() {
                              active = ok;
                              error = !ok;
                            });
                          return;
                        }
                        setState(() {
                          busy = true;
                          active = false;
                        });
                        try {
                          await recording.stop();
                          if (!c.hasApiKey || recording.lastPath == null)
                            throw Exception();
                          final text = await WhisperService().transcribe(
                              recording.lastPath!,
                              c.apiKey!,
                              prefs.studyLanguage.code);
                          scores.add(speechScore(sentences[step - 1], text));
                          if (mounted)
                            setState(() {
                              step++;
                              error = false;
                            });
                        } catch (_) {
                          if (mounted) setState(() => error = true);
                        } finally {
                          await recording.clear();
                          if (mounted) setState(() => busy = false);
                        }
                      },
                child: Text(t(active ? 'placementStop' : 'placementRecord'))),
            TextButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (active) {
                          await recording.cancel();
                        }
                        if (mounted)
                          setState(() {
                            active = false;
                            step = 4;
                            scores.clear();
                          });
                      },
                child: Text(t('placementVocabOnly'))),
          ] else ...[
            Text(t('placementResult'),
                style: Theme.of(context).textTheme.headlineSmall),
            Text('${t('placementVocabulary')}: ~$vocabulary'),
            Text(t(placementLevel(vocabulary, scores).apiValue)),
            if (scores.isNotEmpty) Text(scores.map((s) => '$s%').join(' · ')),
            FilledButton(onPressed: finish, child: Text(t('placementFinish'))),
          ]
        ])));
  }
}
