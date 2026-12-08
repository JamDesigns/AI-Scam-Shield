import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scam_shield_mvp/features/mailbox/mailbox_authorization.dart';
import 'package:scam_shield_mvp/features/mailbox/mailbox_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() =>
      messenger.setMockMethodCallHandler(MailboxAuthorization.channel, null));

  test(
      'native bridge uses mailbox scope operation only, never Premium identity tokens',
      () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(MailboxAuthorization.channel,
        (call) async {
      calls.add(call);
      return {'accessToken': 'mailbox-access-token'};
    });
    expect(await MailboxAuthorization().authorize(MailboxProvider.gmail),
        'mailbox-access-token');
    expect(calls.single.method, 'authorizeGoogle');
    expect(calls.single.arguments, isNull);
  });

  test('Microsoft requires an actual configured public client id', () async {
    var calls = 0;
    messenger.setMockMethodCallHandler(MailboxAuthorization.channel,
        (call) async {
      calls++;
      expect(call.method, 'authorizeMicrosoft');
      expect(
          call.arguments, {'clientId': '12345678-1234-1234-1234-123456789012'});
      return {'accessToken': 'mailbox-access-token'};
    });
    await expectLater(
        MailboxAuthorization().authorize(MailboxProvider.microsoft),
        throwsA(isA<MailboxException>()
            .having((e) => e.code, 'code', 'mailbox_not_configured')));
    expect(calls, 0);
    await MailboxAuthorization().authorize(MailboxProvider.microsoft,
        microsoftClientId: '12345678-1234-1234-1234-123456789012');
    expect(calls, 1);
  });

  test('native failures are reduced to fixed codes without platform messages',
      () async {
    messenger.setMockMethodCallHandler(MailboxAuthorization.channel, (_) async {
      throw PlatformException(
          code: 'unexpected-token-secret',
          message: 'private-email@example.invalid');
    });
    await expectLater(
        MailboxAuthorization().authorize(MailboxProvider.gmail),
        throwsA(isA<MailboxException>().having((e) => e.toString(),
            'safe error', 'mailbox_authorization_failed')));
  });

  test('Yahoo requires its own client registration and uses no secret',
      () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(MailboxAuthorization.channel,
        (call) async {
      calls.add(call);
      return {'accessToken': 'yahoo-session-token'};
    });
    await expectLater(MailboxAuthorization().authorize(MailboxProvider.yahoo),
        throwsA(isA<MailboxException>()));
    expect(calls, isEmpty);
    expect(
        await MailboxAuthorization().authorize(MailboxProvider.yahoo,
            yahooClientId: 'public-yahoo-client-id'),
        'yahoo-session-token');
    expect(calls.single.method, 'authorizeYahoo');
    expect(calls.single.arguments, {'clientId': 'public-yahoo-client-id'});
    expect(MailboxConfig.isReady(MailboxProvider.yahoo), isFalse);
  });
}
