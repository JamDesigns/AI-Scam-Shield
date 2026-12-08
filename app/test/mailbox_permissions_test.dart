import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scam_shield_mvp/features/mailbox/mailbox_permissions_page.dart';
import 'package:scam_shield_mvp/i18n/locale_delegates.dart';

import 'all_locales_widgets_test.dart' show pumpLocalizedApp;

void main() {
  Future<void> pumpPage(
          WidgetTester tester, Future<bool> Function(Uri) openExternal) =>
      pumpLocalizedApp(
          tester,
          const Locale('es'),
          MaterialApp(
              locale: const Locale('es'),
              localizationsDelegates: appLocalizationDelegates,
              supportedLocales: const [Locale('es')],
              home: MailboxPermissionsPage(openExternal: openExternal)));

  testWidgets('withdrawal is available without an account or OAuth grant',
      (tester) async {
    final opened = <Uri>[];
    await pumpPage(tester, (uri) async {
      opened.add(uri);
      return true;
    });
    expect(opened, isEmpty);
    expect(find.textContaining('abrir esta página no revoca permisos'),
        findsOneWidget);
    await tester.tap(find.text('Google / Gmail'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Microsoft / Outlook.com / Hotmail'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Microsoft 365 / Entra'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yahoo Mail'));
    await tester.pumpAndSettle();
    expect(opened.map((uri) => uri.toString()), [
      'https://myaccount.google.com/connections',
      'https://account.live.com/consent/Manage',
      'https://myapps.microsoft.com/',
      'https://login.yahoo.com/account/security',
    ]);
    expect(
        opened.every((uri) => !uri.hasQuery && uri.userInfo.isEmpty), isTrue);
    // Returning from a provider never claims a completed revocation.
    expect(find.textContaining('Debes confirmar allí'), findsOneWidget);
  });

  testWidgets(
      'failure to open provider remains retryable without success claim',
      (tester) async {
    var calls = 0;
    await pumpPage(tester, (_) async {
      if (calls++ == 0) throw StateError('sensitive-provider-diagnostic');
      return false;
    });
    await tester.tap(find.text('Google / Gmail'));
    await tester.pumpAndSettle();
    expect(find.text('Algo ha salido mal.'), findsOneWidget);
    expect(find.textContaining('sensitive-provider-diagnostic'), findsNothing);
    await tester.tap(find.text('Google / Gmail'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('Algo ha salido mal.'), findsOneWidget);
  });
}
