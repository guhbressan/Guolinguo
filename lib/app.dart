import 'package:flutter/material.dart';
import 'package:guolinguo/core/app/app_controller.dart';
import 'package:guolinguo/core/theme/app_theme.dart';
import 'package:guolinguo/features/practice/presentation/onboarding_screen.dart';
import 'package:guolinguo/features/practice/presentation/topic_screen.dart';
import 'package:guolinguo/features/practice/presentation/placement_screen.dart';

class GuolinguoApp extends StatefulWidget {
  const GuolinguoApp({super.key});
  @override
  State<GuolinguoApp> createState() => _GuolinguoAppState();
}

class _GuolinguoAppState extends State<GuolinguoApp> {
  final AppController _controller = AppController();
  @override
  void initState() {
    super.initState();
    _controller.initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final rtl = _controller.preferences.appLanguage.isRtl;
          return AppScope(
            controller: _controller,
            child: MaterialApp(
              title: 'Guolinguo',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light,
              builder: (context, child) => Directionality(
                  textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                  child: child!),
              home: !_controller.initialized
                  ? const Scaffold(
                      body: Center(child: CircularProgressIndicator()))
                  : _controller.preferences.onboardingComplete &&
                          _controller.hasApiKey
                      ? (_controller.preferences.placementOffered
                          ? const TopicScreen()
                          : const PlacementScreen(firstRun: true))
                      : const OnboardingScreen(),
            ),
          );
        },
      );
}
