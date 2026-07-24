import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guolinguo/app.dart';
import 'package:guolinguo/features/practice/data/hostel_lesson.dart';
import 'package:guolinguo/features/practice/presentation/practice_screen.dart';

void main() {
  testWidgets('opens with topic selection and Portuguese guidance', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const GuolinguoApp());

    expect(find.textContaining('Sobre o que você'), findsOneWidget);
    expect(find.text('Tema da prática'), findsOneWidget);
    expect(find.text('Gerar 100 exercícios'), findsOneWidget);
    expect(
      find.text('Tradução em português já visível'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.auto_awesome_rounded), findsWidgets);
  });

  testWidgets('practice shows translation and opens the topic search dialog', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: PracticeScreen(lesson: hostelDemoLesson)),
    );
    await tester.pump();

    expect(find.text(hostelDemoLesson.exercises.first.translation), findsOne);
    expect(find.text(hostelDemoLesson.exercises.first.phonetic), findsNothing);

    await tester.tap(find.text('Temas'));
    await tester.pumpAndSettle();

    expect(find.text('Criar prática por tema'), findsOne);
    expect(find.text('Gerar 100 exercícios'), findsOne);
    expect(find.byIcon(Icons.search_rounded), findsOne);
  });
}
