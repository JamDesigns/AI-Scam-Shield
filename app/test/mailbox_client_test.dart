import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scam_shield_mvp/features/mailbox/mailbox_client.dart';

Matcher code(String value) =>
    isA<MailboxException>().having((error) => error.code, 'code', value);

void main() {
  MailboxClient client(MailboxProvider provider,
          Future<http.Response> Function(http.Request) handler) =>
      MailboxClient(
          provider: provider,
          tokenSource: () async => 'private-token',
          client: MockClient(handler));

  test(
      'Gmail profile identifies the granted mailbox using the same read-only token',
      () async {
    final mailbox = client(MailboxProvider.gmail, (request) async {
      expect(request.url.path, '/gmail/v1/users/me/profile');
      expect(request.headers['authorization'], 'Bearer private-token');
      return http.Response('{"emailAddress":"chosen@example.invalid"}', 200);
    });
    expect(await mailbox.profileEmail(), 'chosen@example.invalid');
  });

  test(
      'Gmail listing requests only ten metadata messages, never their originals',
      () async {
    final requests = <http.Request>[];
    final mailbox = client(MailboxProvider.gmail, (request) async {
      requests.add(request);
      expect(request.method, 'GET');
      expect(request.url.host, 'gmail.googleapis.com');
      expect(request.headers['authorization'], 'Bearer private-token');
      expect(request.followRedirects, isFalse);
      if (request.url.path.endsWith('/messages')) {
        expect(request.url.queryParameters['maxResults'], '10');
        expect(request.url.queryParameters['includeSpamTrash'], 'true');
        return http.Response(
            jsonEncode({
              'messages': [
                {'id': 'abc123'}
              ],
              'nextPageToken': 'next_123'
            }),
            200);
      }
      expect(request.url.queryParameters['format'], 'metadata');
      expect(request.url.queryParametersAll['metadataHeaders'],
          ['Subject', 'From', 'Date']);
      return http.Response(
          jsonEncode({
            'payload': {
              'headers': [
                {'name': 'Subject', 'value': '<script>not rendered</script>'},
                {'name': 'From', 'value': 'synthetic@example.invalid'},
              ]
            }
          }),
          200);
    });
    final page = await mailbox.listMessages();
    expect(page.messages.single.subject, '<script>not rendered</script>');
    expect(page.nextCursor, 'next_123');
    expect(requests, hasLength(2));
    expect(
        requests.any((r) => r.url.queryParameters['format'] == 'raw'), isFalse);
  });

  test(
      'selected Gmail message preserves original bytes without reencoding MIME',
      () async {
    final original =
        Uint8List.fromList([0x46, 0x72, 0x6f, 0x6d, 0x3a, 0x20, 0xff]);
    final mailbox = client(MailboxProvider.gmail, (request) async {
      expect(request.url.path, '/gmail/v1/users/me/messages/a1');
      expect(request.url.queryParameters, {'format': 'raw'});
      return http.Response(
          jsonEncode({'raw': base64Url.encode(original).replaceAll('=', '')}),
          200);
    });
    expect(await mailbox.fetchOriginal('a1'), orderedEquals(original));
  });

  test('malformed Gmail raw and oversized original are rejected', () async {
    for (final raw in [
      '',
      '<html>visible text only</html>',
      'ab+/',
      'a',
      'YQ===',
      'Y=Q=',
      '=YQ'
    ]) {
      final mailbox = client(MailboxProvider.gmail,
          (_) async => http.Response(jsonEncode({'raw': raw}), 200));
      await expectLater(
          mailbox.fetchOriginal('a1'), throwsA(code('invalid_original')));
    }
    final original = Uint8List(MailboxClient.maxOriginalBytes + 1);
    final mailbox = client(
        MailboxProvider.gmail,
        (_) async => http.Response(
            jsonEncode({'raw': base64Url.encode(original)}), 200));
    await expectLater(
        mailbox.fetchOriginal('a1'), throwsA(isA<MailboxException>()));
  });

  test('a Gmail original at the size limit validates without regex recursion',
      () async {
    final original = Uint8List(MailboxClient.maxOriginalBytes);
    original[original.length - 1] = 255;
    final mailbox = client(
        MailboxProvider.gmail,
        (_) async => http.Response(
            jsonEncode({'raw': base64Url.encode(original)}), 200));
    final bytes = await mailbox.fetchOriginal('a1');
    expect(bytes.length, original.length);
    expect(bytes.last, 255);
  });

  test('Microsoft lists only envelope fields and gets MIME only when selected',
      () async {
    var originals = 0;
    final mailbox = client(MailboxProvider.microsoft, (request) async {
      if (request.url.path.endsWith(r'/$value')) {
        originals++;
        expect(request.url.pathSegments,
            ['v1.0', 'me', 'messages', 'id/with+base64=', r'$value']);
        return http.Response.bytes([70, 114, 111, 109, 58, 255], 200);
      }
      expect(request.url.queryParameters[r'$top'], '10');
      expect(request.url.queryParameters[r'$select'],
          'id,subject,from,receivedDateTime');
      return http.Response(
          jsonEncode({
            'value': [
              {
                'id': 'id/with+base64=',
                'subject': 'Synthetic',
                'from': {
                  'emailAddress': {'address': 'test@example.invalid'}
                },
                'receivedDateTime': '2026-12-08T00:00:00Z',
              }
            ]
          }),
          200);
    });
    final page = await mailbox.listMessages();
    expect(originals, 0);
    expect(page.messages.single.from, 'test@example.invalid');
    expect(await mailbox.fetchOriginal(page.messages.single.id),
        [70, 114, 111, 109, 58, 255]);
    expect(originals, 1);
  });

  test(
      'Microsoft accepts only validated next-page URLs and sends no token elsewhere',
      () async {
    var requests = 0;
    final mailbox = client(MailboxProvider.microsoft, (_) async {
      requests++;
      return http.Response('{"value":[]}', 200);
    });
    for (final cursor in [
      'https://evil.invalid/v1.0/me/messages',
      'https://graph.microsoft.com.evil.invalid/v1.0/me/messages',
      'http://graph.microsoft.com/v1.0/me/messages',
      'https://token@graph.microsoft.com/v1.0/me/messages',
      'https://graph.microsoft.com:443/v1.0/me/messages',
      'https://graph.microsoft.com/v1.0/users/another/messages',
      'https://graph.microsoft.com/v1.0/me/messages?\$expand=attachments',
      'https://graph.microsoft.com/v1.0/me/messages?\$top=1000',
      'https://graph.microsoft.com/v1.0/me/messages?\$top=10&\$top=100',
      'https://graph.microsoft.com/v1.0/me/messages#secret',
    ]) {
      await expectLater(mailbox.listMessages(cursor: cursor),
          throwsA(code('invalid_cursor')));
    }
    expect(requests, 0);
    await mailbox.listMessages(
        cursor:
            'https://graph.microsoft.com/v1.0/me/messages?\$top=10&\$skiptoken=opaque');
    expect(requests, 1);
  });

  test(
      'errors never expose provider response bodies, bearer tokens or identifiers',
      () async {
    for (final status in [301, 401, 403, 404, 429, 500]) {
      final mailbox = client(
          MailboxProvider.gmail,
          (_) async => http.Response(
              'private-token secret-mail@example.invalid secret message body',
              status));
      try {
        await mailbox.listMessages();
        fail('Expected a safe error');
      } catch (error) {
        expect(error, isA<MailboxException>());
        expect(error.toString(), isNot(contains('private-token')));
        expect(error.toString(), isNot(contains('secret')));
      }
    }
  });

  test('message identifiers cannot add paths or query parameters', () async {
    var requests = 0;
    final mailbox = client(MailboxProvider.gmail, (_) async {
      requests++;
      return http.Response('{}', 200);
    });
    for (final id in ['../messages', 'id?format=full', 'id#fragment', 'id\n']) {
      await expectLater(
          mailbox.fetchOriginal(id), throwsA(code('invalid_message')));
    }
    expect(requests, 0);
  });

  test('unbounded provider pages are rejected before metadata fan-out',
      () async {
    var requests = 0;
    final mailbox = client(MailboxProvider.gmail, (_) async {
      requests++;
      return http.Response(
          jsonEncode({
            'messages': List.generate(11, (i) => {'id': 'a$i'})
          }),
          200);
    });
    await expectLater(
        mailbox.listMessages(), throwsA(code('invalid_response')));
    expect(requests, 1);
  });

  test('stream limit cancels further download without content-length',
      () async {
    var cancelled = false;
    late StreamController<List<int>> body;
    body = StreamController<List<int>>(onListen: () {
      body.add(Uint8List(MailboxClient.maxOriginalBytes));
      body.add([1]);
    }, onCancel: () {
      cancelled = true;
    });
    final mailbox = MailboxClient(
        provider: MailboxProvider.microsoft,
        tokenSource: () async => 'private-token',
        client: _StreamClient(body.stream));
    await expectLater(
        mailbox.fetchOriginal('id'), throwsA(code('original_too_large')));
    expect(cancelled, isTrue);
    await body.close();
  });

  test(
      'stalled response body has a total deadline and cancels its subscription',
      () async {
    var cancelled = false;
    final body = StreamController<List<int>>(onCancel: () {
      cancelled = true;
    });
    final mailbox = MailboxClient(
        provider: MailboxProvider.microsoft,
        tokenSource: () async => 'private-token',
        client: _StreamClient(body.stream),
        timeout: const Duration(milliseconds: 100));
    await expectLater(mailbox.fetchOriginal('id'), throwsA(code('timeout')));
    expect(cancelled, isTrue);
    await body.close();
  });

  test('invalid token and closed connection never perform network requests',
      () async {
    var requests = 0;
    final transport = MockClient((_) async {
      requests++;
      return http.Response('{}', 200);
    });
    final mailbox = MailboxClient(
        provider: MailboxProvider.gmail,
        tokenSource: () async => 'token\nInjected: header',
        client: transport);
    await expectLater(
        mailbox.listMessages(), throwsA(code('authorization_required')));
    mailbox.close();
    await expectLater(
        mailbox.listMessages(), throwsA(code('connection_closed')));
    expect(requests, 0);
  });
  test('closing a connection cancels active body with an injected client',
      () async {
    var cancelled = false;
    final subscribed = Completer<void>();
    final body = StreamController<List<int>>(
        onListen: () => subscribed.complete(),
        onCancel: () {
          cancelled = true;
        });
    final mailbox = MailboxClient(
        provider: MailboxProvider.microsoft,
        tokenSource: () async => 'private-token',
        client: _StreamClient(body.stream));
    final assertion = expectLater(
        mailbox.fetchOriginal('id'), throwsA(code('connection_closed')));
    await subscribed.future;
    mailbox.close();
    await assertion;
    expect(cancelled, isTrue);
    await body.close();
  });
}

class _StreamClient extends http.BaseClient {
  _StreamClient(this.body);
  final Stream<List<int>> body;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(body, 200);
}
