import 'dart:convert';
import 'dart:io';

class WhisperService {
  Future<String> transcribe(String path, String apiKey, String language) async {
    final client = HttpClient();
    try {
      final request = await client
          .postUrl(
              Uri.parse('https://api.groq.com/openai/v1/audio/transcriptions'))
          .timeout(const Duration(seconds: 20));
      final boundary = 'guolinguo${DateTime.now().microsecondsSinceEpoch}';
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $apiKey');
      request.headers.set(HttpHeaders.contentTypeHeader,
          'multipart/form-data; boundary=$boundary');
      void field(String name, String value) => request.write(
          '--$boundary\r\nContent-Disposition: form-data; name="$name"\r\n\r\n$value\r\n');
      field('model', 'whisper-large-v3-turbo');
      field('language', language);
      request.write(
          '--$boundary\r\nContent-Disposition: form-data; name="file"; filename="recording.m4a"\r\nContent-Type: audio/mp4\r\n\r\n');
      request.add(await File(path).readAsBytes());
      request.write('\r\n--$boundary--\r\n');
      final response =
          await request.close().timeout(const Duration(seconds: 45));
      final body = await utf8.decoder
          .bind(response)
          .join()
          .timeout(const Duration(seconds: 45));
      if (response.statusCode != 200)
        throw const HttpException('Transcription failed');
      return (jsonDecode(body) as Map<String, dynamic>)['text'] as String;
    } finally {
      client.close(force: true);
    }
  }
}
