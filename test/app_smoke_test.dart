import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guolinguo/app.dart';

void main() {
  testWidgets('opens with topic selection and Portuguese guidance', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const GuolinguoApp());

    expect(find.textContaining('Sobre o que você'), findsOneWidget);
    expect(find.text('Tema da prática'), findsOneWidget);
    expect(find.text('Criar prática com IA'), findsOneWidget);
    expect(
      find.text('Tradução em português já visível'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.auto_awesome_rounded), findsWidgets);
  });
}
