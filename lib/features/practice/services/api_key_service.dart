import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiKeyService {
  ApiKeyService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();
  static const String _key = 'groq_api_key';
  final FlutterSecureStorage _storage;

  Future<String?> read() async {
    try {
      return await _storage.read(key: _key);
    } on Object {
      return null;
    }
  }

  Future<void> save(String value) =>
      _storage.write(key: _key, value: value.trim());
  Future<void> remove() => _storage.delete(key: _key);
  String masked(String? value) {
    final key = value?.trim() ?? '';
    if (key.length < 8) return '';
    return '${key.substring(0, 4)}••••••••${key.substring(key.length - 4)}';
  }
}
