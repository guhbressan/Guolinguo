import 'dart:convert';

import 'package:guolinguo/features/progress/domain/progress_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProgressService {
  static const String _storageKey = 'progress_state_v1';

  Future<ProgressState> load({DateTime? now}) async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_storageKey);
    if (raw == null) {
      final fresh = ProgressState.fresh(now: now);
      await save(fresh);
      return fresh;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) throw const FormatException();
      final state = ProgressState.fromJson(
        Map<String, Object?>.from(decoded),
        now: now,
      );
      await save(state);
      return state;
    } on Object {
      final fresh = ProgressState.fresh(now: now);
      await save(fresh);
      return fresh;
    }
  }

  Future<void> save(ProgressState state) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_storageKey, jsonEncode(state.toJson()));
  }

  Future<void> clear() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_storageKey);
  }
}
