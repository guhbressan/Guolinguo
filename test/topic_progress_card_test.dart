import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guolinguo/core/app/app_controller.dart';
import 'package:guolinguo/features/progress/domain/progress_state.dart';
import 'package:guolinguo/features/practice/domain/practice_preferences.dart';
import 'package:guolinguo/features/practice/presentation/topic_screen.dart';

void main() {
  testWidgets('daily progress card fits on a compact phone', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = AppController()
      ..initialized = true
      ..apiKey = 'test-key'
      ..preferences = const PracticePreferences(onboardingComplete: true)
      ..progress = ProgressState.fresh(now: DateTime.now());

    await tester.pumpWidget(MaterialApp(
      home: AppScope(
        controller: controller,
        child: const TopicScreen(),
      ),
    ));
    await tester.pump();

    expect(find.text('0/5 frases • 0/1 min'), findsOneWidget);
    expect(find.byTooltip('Meu progresso'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
