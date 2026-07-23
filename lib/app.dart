import 'package:flutter/material.dart';
import 'package:guolinguo/core/theme/app_theme.dart';
import 'package:guolinguo/features/practice/presentation/practice_screen.dart';

class GuolinguoApp extends StatelessWidget {
  const GuolinguoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Guolinguo',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const PracticeScreen(),
    );
  }
}
