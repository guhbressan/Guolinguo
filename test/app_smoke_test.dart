import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guolinguo/core/app/app_controller.dart';
import 'package:guolinguo/features/practice/data/hostel_lesson.dart';
import 'package:guolinguo/features/practice/domain/app_language.dart';
import 'package:guolinguo/features/practice/domain/practice_preferences.dart';
import 'package:guolinguo/features/practice/presentation/onboarding_screen.dart';
import 'package:guolinguo/features/practice/presentation/practice_screen.dart';

void main() {
  testWidgets('first launch shows language and voice setup',
      (WidgetTester tester) async {
    final controller = AppController()..initialized = true;
    await tester.pumpWidget(
      MaterialApp(
        home: AppScope(
          controller: controller,
          child: const OnboardingScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Guolinguo'), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<AppLanguage>), findsNWidgets(2));
    expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);
    expect(find.text('Continuar'), findsOneWidget);
  });

  testWidgets('practice shows question, translation and compact controls',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PracticeScreen(
          lesson: hostelDemoLesson,
          preferences: PracticePreferences(),
          apiKey: 'test-key',
        ),
      ),
    );
    await tester.pump();

    expect(
      find.text(hostelDemoLesson.exercises.first.translation),
      findsOneWidget,
    );
    // The reference-audio speaker and the play-my-recording button must stay
    // visually distinct: one plays the app's voice, the other the user's.
    expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);
    expect(find.byIcon(Icons.record_voice_over_rounded), findsOneWidget);
    expect(find.byType(OutlinedButton), findsWidgets);
    expect(find.byType(FilledButton), findsWidgets);
  });
}
