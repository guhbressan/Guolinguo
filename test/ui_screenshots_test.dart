import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guolinguo/core/app/app_controller.dart';
import 'package:guolinguo/core/theme/app_theme.dart';
import 'package:guolinguo/features/practice/data/hostel_lesson.dart';
import 'package:guolinguo/features/practice/domain/practice_preferences.dart';
import 'package:guolinguo/features/practice/presentation/practice_screen.dart';
import 'package:guolinguo/features/practice/presentation/settings_screen.dart';
import 'package:guolinguo/features/practice/presentation/topic_screen.dart';
import 'package:guolinguo/features/progress/domain/progress_state.dart';
import 'package:guolinguo/features/progress/presentation/progress_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _printsDir = 'prints';
const _takeScreenshots = bool.fromEnvironment('SCREENSHOTS');
const _fontFiles = [
  'Roboto-Thin.ttf',
  'Roboto-Light.ttf',
  'Roboto-Regular.ttf',
  'Roboto-Medium.ttf',
  'Roboto-Bold.ttf',
  'Roboto-Black.ttf',
  'MaterialIcons-Regular.otf',
];

/// Material fonts shipped with the Flutter SDK that is running this test.
/// Prefers `FLUTTER_ROOT`, then the SDK that owns [Platform.resolvedExecutable].
String? _materialFontsDir() {
  final roots = <String>[];
  final envRoot = Platform.environment['FLUTTER_ROOT'];
  if (envRoot != null && envRoot.isNotEmpty) roots.add(envRoot);

  final exe = Platform.resolvedExecutable.replaceAll('\\', '/');
  const marker = '/bin/cache/dart-sdk/';
  final index = exe.indexOf(marker);
  if (index != -1) roots.add(exe.substring(0, index));

  for (final root in roots) {
    final dir = '${root.replaceAll('\\', '/')}/bin/cache/artifacts/material_fonts';
    if (_fontFiles.every((file) => File('$dir/$file').existsSync())) return dir;
  }
  return null;
}

Future<ByteData> _fontBytes(String fontsDir, String filename) async {
  final bytes = await File('$fontsDir/$filename').readAsBytes();
  return ByteData.sublistView(bytes);
}

ThemeData _screenshotTheme() {
  final typography = Typography.material2021(platform: TargetPlatform.android);
  final textTheme = typography.black.apply(fontFamily: 'Roboto');
  const buttonText = TextStyle(
    fontFamily: 'Roboto',
    fontWeight: FontWeight.w700,
    fontSize: 16,
  );
  return AppTheme.light.copyWith(
    typography: typography.copyWith(
      black: typography.black.apply(fontFamily: 'Roboto'),
      white: typography.white.apply(fontFamily: 'Roboto'),
    ),
    textTheme: textTheme,
    primaryTextTheme: typography.white.apply(fontFamily: 'Roboto'),
    appBarTheme: AppTheme.light.appBarTheme.copyWith(
      titleTextStyle: const TextStyle(
        fontFamily: 'Roboto',
        color: AppColors.ink,
        fontWeight: FontWeight.w800,
        fontSize: 20,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        disabledForegroundColor: Colors.white70,
        minimumSize: const Size(0, 52),
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primaryDark,
        minimumSize: const Size(0, 52),
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(textStyle: buttonText),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fontsDir = _materialFontsDir();
  final canExport = _takeScreenshots && fontsDir != null;

  setUpAll(() async {
    final dir = fontsDir;
    if (!canExport || dir == null) return;
    // Widget tests force the default family to "Ahem". Register Roboto under
    // both names so button/AppBar labels are real glyphs, not boxes.
    for (final family in ['Roboto', 'Ahem']) {
      final loader = FontLoader(family);
      for (final file in _fontFiles.where((name) => name.endsWith('.ttf'))) {
        loader.addFont(_fontBytes(dir, file));
      }
      await loader.load();
    }
    final icons = FontLoader('MaterialIcons')
      ..addFont(_fontBytes(dir, 'MaterialIcons-Regular.otf'));
    await icons.load();
    Directory(_printsDir).createSync(recursive: true);
  });

  testWidgets('export phone screenshots', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final now = DateTime.now();
    final days = [
      for (var i = 1; i <= 3; i++)
        ProgressState.dayKey(now.subtract(Duration(days: i))),
    ];
    final progress = ProgressState(
      displayName: 'Marina',
      avatarIndex: 2,
      totalPoints: 320,
      totalWords: 145,
      totalPhrases: 32,
      totalStudySeconds: 2400,
      totalSpeakingSeconds: 780,
      scoreTotal: 420,
      scoreCount: 5,
      currentStreak: 3,
      bestStreak: 5,
      streakFreezes: 1,
      todayKey: ProgressState.dayKey(now),
      todayPoints: 30,
      todayPhrases: 3,
      todayStudySeconds: 40,
      dailyStudyMinutesGoal: 1,
      lastCompletedDay: days.first,
      completedDays: days,
      practicedPhraseKeys: const ['one', 'two'],
    );
    final controller = AppController()
      ..initialized = true
      ..apiKey = 'test-key'
      ..preferences = const PracticePreferences(
        onboardingComplete: true,
        lastTopic: 'No hostel',
        recentTopics: ['No hostel'],
        pinnedTopics: ['No hostel'],
      )
      ..progress = progress;

    final screens = <String, Widget>{
      'home': const TopicScreen(),
      'practice': const PracticeScreen(
        lesson: hostelDemoLesson,
        preferences: PracticePreferences(),
        apiKey: 'test-key',
      ),
      'progress': const ProgressScreen(),
      'settings': const SettingsScreen(),
    };

    for (final entry in screens.entries) {
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            theme: _screenshotTheme(),
            debugShowCheckedModeBanner: false,
            home: AppScope(controller: controller, child: entry.value),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(() async {
        final context = tester.element(find.byType(MaterialApp));
        await precacheImage(
          const AssetImage('assets/branding/guolinguo_icon.png'),
          context,
        );
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 3);
        expect(image.width, 1080, reason: '${entry.key} width');
        expect(image.height, 2400, reason: '${entry.key} height');
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('$_printsDir/${entry.key}.png')
            .writeAsBytes(data!.buffer.asUint8List(), flush: true);
        image.dispose();
      });

      // Drain expected plugin / ListTile debug exceptions from widget tests.
      while (tester.takeException() != null) {}
    }
  }, skip: !canExport);
}
