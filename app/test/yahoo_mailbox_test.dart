import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scam_shield_mvp/features/mailbox/mailbox_client.dart';
import 'package:scam_shield_mvp/features/mailbox/yahoo_mailbox_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() =>
      messenger.setMockMethodCallHandler(YahooMailboxClient.channel, null));

  YahooMailboxClient client() => YahooMailboxClient(
      tokenSource: () async => 'private-yahoo-token',
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.toString(),
            'https://api.login.yahoo.com/openid/v1/userinfo');
        expect(request.followRedirects, isFalse);
        expect(request.headers['authorization'], 'Bearer private-yahoo-token');
        return http.Response('{"email":"synthetic@yahoo.com"}', 200);
      }));

  test('Yahoo uses its own native read transport and preserves original octets',
      () async {
    final calls = <MethodCall>[];
    final original = Uint8List.fromList(
        [70, 114, 111, 109, 58, 32, 120, 13, 10, 13, 10, 255, 0, 128]);
    messenger.setMockMethodCallHandler(YahooMailboxClient.channel,
        (call) async {
      calls.add(call);
      if (call.method == 'close') return null;
      expect(call.arguments['email'], 'synthetic@yahoo.com');
      expect(call.arguments['accessToken'], 'private-yahoo-token');
      if (call.method == 'original') return original;
      return {
        'messages': [
          {'id': '77:12', 'subject': 'Test', 'from': 'sender', 'date': ''}
        ],
        'nextCursor': '77:10'
      };
    });
    final mailbox = client();
    expect(await mailbox.profileEmail(), 'synthetic@yahoo.com');
    expect((await mailbox.listMessages()).messages.single.id, '77:12');
    await mailbox.listMessages(cursor: '77:10');
    expect(calls.last.arguments['cursor'], '77:10');
    expect(await mailbox.fetchOriginal('77:12'), orderedEquals(original));
    mailbox.close();
    await Future<void>.delayed(Duration.zero);
    expect(calls.last.method, 'close');
    expect(calls.last.arguments, isNull);
    final count = calls.length;
    await expectLater(
        mailbox.fetchOriginal('77:12'), throwsA(isA<MailboxException>()));
    expect(calls.length, count);
  });

  test('invalid identifiers and missing identity cannot reach IMAP', () async {
    var calls = 0;
    messenger.setMockMethodCallHandler(YahooMailboxClient.channel, (_) async {
      calls++;
      return null;
    });
    final mailbox = client();
    await expectLater(mailbox.listMessages(), throwsA(isA<MailboxException>()));
    await expectLater(mailbox.listMessages(cursor: 'https://attacker.invalid'),
        throwsA(isA<MailboxException>()));
    await expectLater(mailbox.fetchOriginal('1:1\r\nSTORE'),
        throwsA(isA<MailboxException>()));
    expect(calls, 0);
    mailbox.close();
  });

  test('oversized raw message and provider details do not leak', () async {
    final mailbox = client();
    await mailbox.profileEmail();
    final oversized = Uint8List(MailboxClient.maxOriginalBytes + 1)..[0] = 123;
    messenger.setMockMethodCallHandler(YahooMailboxClient.channel,
        (call) async {
      if (call.method == 'original') return oversized;
      throw PlatformException(
          code: 'private-email-token', message: 'secret-mailbox-details');
    });
    await expectLater(
        mailbox.fetchOriginal('1:1'),
        throwsA(isA<MailboxException>()
            .having((e) => e.code, 'code', 'original_too_large')));
    await expectLater(
        mailbox.listMessages(),
        throwsA(isA<MailboxException>().having(
            (e) => e.toString(), 'safe error', 'provider_unavailable')));
    mailbox.close();
  });

  test('unbounded native pages and bad metadata are rejected', () async {
    final mailbox = client();
    await mailbox.profileEmail();
    messenger.setMockMethodCallHandler(
        YahooMailboxClient.channel,
        (_) async => {
              'messages': List.filled(
                  11, {'id': '1:1', 'subject': '', 'from': '', 'date': ''})
            });
    await expectLater(mailbox.listMessages(), throwsA(isA<MailboxException>()));
    mailbox.close();
  });

  test('closing during a native download never delivers the original',
      () async {
    final mailbox = client();
    await mailbox.profileEmail();
    final download = Completer<Uint8List>();
    messenger.setMockMethodCallHandler(YahooMailboxClient.channel,
        (call) async {
      if (call.method == 'original') return download.future;
      return null;
    });
    final result = mailbox.fetchOriginal('1:1');
    final rejected = expectLater(
        result,
        throwsA(isA<MailboxException>()
            .having((e) => e.code, 'code', 'connection_closed')));
    await Future<void>.delayed(Duration.zero);
    mailbox.close();
    download.complete(Uint8List.fromList([1, 255, 0, 128]));
    await rejected;
  });
}
