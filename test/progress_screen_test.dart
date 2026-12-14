import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guolinguo/core/app/app_controller.dart';
import 'package:guolinguo/features/progress/domain/progress_state.dart';
import 'package:guolinguo/features/progress/presentation/progress_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('shows the local profile, daily goal and accumulated metrics',
      (tester) async {
    final controller = AppController()
      ..progress = ProgressState.fresh(now: DateTime.now())
          .updateProfile(name: 'FalanteTeste', avatar: 2);

    await tester.pumpWidget(MaterialApp(
      home: AppScope(
        controller: controller,
        child: const ProgressScreen(),
      ),
    ));

    expect(find.text('Meu progresso'), findsOneWidget);
    expect(find.text('FalanteTeste'), findsOneWidget);
    expect(find.text('Intensiva de hoje'), findsOneWidget);
    expect(find.text('0/5 frases'), findsOneWidget);
    expect(find.text('0/1 minuto'), findsOneWidget);
    expect(find.text('Alterar meta'), findsOneWidget);
    expect(find.text('Estatísticas gerais'), findsOneWidget);
  });

  testWidgets('lets the user choose a custom goal from the progress screen',
      (tester) async {
    final controller = AppController()
      ..progress = ProgressState.fresh(now: DateTime.now());

    await tester.pumpWidget(MaterialApp(
      home: AppScope(
        controller: controller,
        child: const ProgressScreen(),
      ),
    ));

    await tester.tap(find.text('Alterar meta'));
    await tester.pumpAndSettle();
    expect(find.text('Meta diária de estudo'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '17');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(controller.progress.dailyStudyMinutesGoal, 17);
    expect(find.text('0/17 minutos'), findsOneWidget);
  });
}
