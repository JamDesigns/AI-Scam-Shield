import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:scam_shield_mvp/core/api_client.dart';
import 'package:scam_shield_mvp/features/scan/analysis_request_keys.dart';
import 'package:scam_shield_mvp/features/scan/scan_service.dart';

class _UploadClient extends http.BaseClient {
  int calls = 0;
  http.MultipartRequest? captured;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    calls++;
    captured = request as http.MultipartRequest;
    return http.StreamedResponse(Stream.value(utf8.encode('{"email":{}}')), 200,
        headers: {'content-type': 'application/json'});
  }
}

void main() {
  test('selected original uploads exact bytes with API auth and a generic name',
      () async {
    final client = _UploadClient();
    final api = ApiClient(
        deviceId: 'device',
        accessToken: 'api-session',
        localeLanguageCode: 'es',
        baseUrl: 'https://api.invalid',
        client: client);
    final bytes = utf8.encode('From: sender@example.invalid\r\n\r\ncontent');
    await ScanService(api)
        .analyzeEmailBytes(bytes: bytes, idempotencyKey: 'key');
    final request = client.captured!;
    expect(request.url.path, '/email-analysis');
    expect(request.headers['authorization'], 'Bearer api-session');
    expect(request.headers['Idempotency-Key'], 'key');
    expect(request.fields, {'outputLanguage': 'es'});
    expect(request.files.single.filename, 'selected-message.eml');
    expect(request.files.single.contentType.toString(), 'message/rfc822');
    expect(await request.files.single.finalize().toBytes(), bytes);
    api.close();
  });

  test('empty and oversized originals fail before making any API request',
      () async {
    final client = _UploadClient();
    final api = ApiClient(
        deviceId: 'device',
        accessToken: 'api-session',
        localeLanguageCode: 'es',
        client: client);
    for (final bytes in [<int>[], List<int>.filled(5 * 1024 * 1024 + 1, 0)]) {
      await expectLater(api.postEmailBytes(bytes, idempotencyKey: 'key'),
          throwsArgumentError);
    }
    expect(client.calls, 0);
    api.close();
  });

  test(
      'downloaded and imported copies share retry identity but languages differ',
      () async {
    final directory = await Directory.systemTemp.createTemp('mailbox-hash-');
    try {
      final bytes = utf8.encode('From: test@example.invalid\r\n\r\noriginal');
      final file = File('${directory.path}/copy.eml');
      await file.writeAsBytes(bytes);
      final signature = AnalysisRequestKeys.emailBytesSignature(bytes, 'es');
      expect(
          signature,
          await AnalysisRequestKeys.fileSignature(
              path: file.path,
              modality: 'email',
              contextText: '',
              language: 'es'));
      expect(signature,
          isNot(AnalysisRequestKeys.emailBytesSignature(bytes, 'en')));
    } finally {
      await directory.delete(recursive: true);
    }
  });
}
