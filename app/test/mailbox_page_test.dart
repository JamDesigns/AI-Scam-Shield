import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scam_shield_mvp/features/mailbox/mailbox_authorization.dart';
import 'package:scam_shield_mvp/features/mailbox/mailbox_page.dart';
import 'package:scam_shield_mvp/i18n/locale_delegates.dart';

import 'all_locales_widgets_test.dart' show pumpLocalizedApp;

class _Authorization extends MailboxAuthorization {
  int calls = 0;
  @override
  Future<String> authorize(MailboxProvider provider,
      {String microsoftClientId = MailboxConfig.microsoftClientId,
      String yahooClientId = MailboxConfig.yahooClientId}) async {
    calls++;
    return 'private-token';
  }
}

void main() {
  const locale = Locale('es');

  Future<void> pumpPage(WidgetTester tester, Widget page) => pumpLocalizedApp(
      tester,
      locale,
      MaterialApp(
          locale: locale,
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: const [locale],
          home: page));

  testWidgets('default feature gates prevent OAuth and all mailbox requests',
      (tester) async {
    final authorization = _Authorization();
    var network = 0;
    await pumpPage(
        tester,
        MailboxPage(
            authorization: authorization,
            client: MockClient((_) async {
              network++;
              return http.Response('{}', 200);
            })));
    await tester.tap(find.text('Gmail / Google Workspace'));
    await tester.pumpAndSettle();
    expect(authorization.calls, 0);
    expect(network, 0);
    expect(find.text('Pendiente de configuración y aprobación del proveedor'),
        findsNWidgets(3));
  });

  testWidgets('canceling the broad read-permission explanation grants nothing',
      (tester) async {
    final authorization = _Authorization();
    await pumpPage(
        tester,
        MailboxPage(
            enabled: true, googleReady: true, authorization: authorization));
    await tester.tap(find.text('Gmail / Google Workspace'));
    await tester.pumpAndSettle();
    expect(find.textContaining('no solo un mensaje'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(authorization.calls, 0);
  });

  testWidgets(
      'selection returns an original to caller without analyzing or uploading',
      (tester) async {
    final authorization = _Authorization();
    final requests = <http.Request>[];
    SelectedMailboxEmail? selected;
    final original = utf8.encode('From: synthetic@example.invalid\r\n\r\nTest');
    final transport = MockClient((request) async {
      requests.add(request);
      if (request.url.path.endsWith('/profile')) {
        return http.Response('{"emailAddress":"test@example.invalid"}', 200);
      }
      if (request.url.queryParameters['format'] == 'raw') {
        return http.Response(
            jsonEncode({'raw': base64Url.encode(original)}), 200);
      }
      if (request.url.queryParameters['format'] == 'metadata') {
        return http.Response(
            jsonEncode({
              'payload': {
                'headers': [
                  {'name': 'Subject', 'value': 'Correo sintético'},
                ]
              }
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'});
      }
      return http.Response('{"messages":[{"id":"a1"}]}', 200);
    });
    await pumpPage(
        tester,
        Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () async {
                      selected = await Navigator.of(context)
                          .push<SelectedMailboxEmail>(MaterialPageRoute(
                              builder: (_) => MailboxPage(
                                  enabled: true,
                                  googleReady: true,
                                  authorization: authorization,
                                  client: transport)));
                    },
                    child: const Text('Abrir prueba')))));
    await tester.tap(find.text('Abrir prueba'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gmail / Google Workspace'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuar al proveedor'));
    await tester.pumpAndSettle();
    expect(authorization.calls, 1);
    expect(find.text('Correo sintético'), findsOneWidget);
    expect(find.text('test@example.invalid'), findsOneWidget);
    expect(requests, hasLength(3));
    await tester.tap(find.text('Correo sintético'));
    await tester.pumpAndSettle();
    expect(selected?.provider, MailboxProvider.gmail);
    expect(selected?.bytes, orderedEquals(original));
    expect(requests, hasLength(4));
    expect(
        requests.every(
            (r) => r.method == 'GET' && r.url.host == 'gmail.googleapis.com'),
        isTrue);
    expect(find.text('Abrir prueba'), findsOneWidget);
    selected?.bytes.fillRange(0, selected!.bytes.length, 0);
  });

  testWidgets('forgetting connection does not revoke or sign out any account',
      (tester) async {
    final authorization = _Authorization();
    var requests = 0;
    await pumpPage(
        tester,
        MailboxPage(
            enabled: true,
            googleReady: true,
            authorization: authorization,
            client: MockClient((request) async {
              requests++;
              expect(request.method, 'GET');
              if (request.url.path.endsWith('/profile')) {
                return http.Response(
                    '{"emailAddress":"test@example.invalid"}', 200);
              }
              return http.Response('{"messages":[]}', 200);
            })));
    await tester.tap(find.text('Gmail / Google Workspace'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuar al proveedor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Olvidar esta conexión'));
    await tester.pumpAndSettle();
    expect(requests, 2);
    expect(authorization.calls, 1);
    expect(find.text('Gmail / Google Workspace'), findsOneWidget);
  });

  testWidgets(
      'opening withdrawal clears the mailbox before leaving the selector',
      (tester) async {
    var requests = 0;
    final authorization = _Authorization();
    await pumpPage(
        tester,
        MailboxPage(
            enabled: true,
            googleReady: true,
            authorization: authorization,
            client: MockClient((request) async {
              requests++;
              return http.Response(
                  request.url.path.endsWith('/profile')
                      ? '{"emailAddress":"private@example.invalid"}'
                      : '{"messages":[]}',
                  200);
            })));
    await tester.tap(find.text('Gmail / Google Workspace'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuar al proveedor'));
    await tester.pumpAndSettle();
    expect(find.text('private@example.invalid'), findsOneWidget);
    await tester.tap(find.byTooltip('Retirar acceso al correo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Debes confirmar allí'), findsOneWidget);
    Navigator.of(tester.element(find.text('Retirar acceso al correo'))).pop();
    await tester.pumpAndSettle();
    expect(find.text('private@example.invalid'), findsNothing);
    expect(find.text('Olvidar esta conexión'), findsNothing);
    expect(find.text('Gmail / Google Workspace'), findsOneWidget);
    expect(authorization.calls, 1);
    expect(requests, 2);
  });

  testWidgets('Yahoo requires both access and processing approval',
      (tester) async {
    final authorization = _Authorization();
    for (final approved in [false, true]) {
      await pumpPage(
          tester,
          MailboxPage(
              key: ValueKey(approved),
              enabled: true,
              yahooReady: !approved,
              yahooProcessingApproved: approved,
              yahooClientId: 'public-yahoo-client',
              authorization: authorization));
      await tester.tap(find.text('Yahoo Mail'));
      await tester.pumpAndSettle();
      expect(authorization.calls, 0);
      expect(find.text('Conectar un buzón'), findsNothing);
    }
  });
}
