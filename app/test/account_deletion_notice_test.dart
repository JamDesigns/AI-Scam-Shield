import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scam_shield_mvp/core/premium_account_service.dart';
import 'package:scam_shield_mvp/features/premium/account_device_page.dart';
import 'package:scam_shield_mvp/i18n/app_localizations.dart';
import 'account_device_page_test.dart' show FakeAccountService, labels;
import 'luminous_design_test.dart' as design;
import 'locale_preview.dart';

PremiumAccountStatus status(
        {bool premium = true, DateTime? expiry, bool pending = false}) =>
    PremiumAccountStatus(
        linked: true,
        activeOnThisDevice: true,
        isPremium: premium,
        expiresAt: expiry,
        subscriptionSyncPending: pending,
        deletionAvailable: true);

class RefreshAccountService extends FakeAccountService {
  bool unavailable = false;
  @override
  Future<PremiumAccountStatus> status() async {
    if (unavailable) throw StateError('offline');
    return super.status();
  }
}

void main() {
  setUpAll(loadLocalePreviewFonts);
  test('account status parses expiry without granting access from a date', () {
    final parsed = PremiumAccountStatus.fromJson({
      'expiresAt': '2040-12-31T23:59:00Z',
      'isPremium': false,
      'syncPending': true,
    });
    expect(parsed.expiresAt, DateTime.utc(2040, 12, 31, 23, 59));
    expect(parsed.isPremium, isFalse);
    expect(parsed.subscriptionSyncPending, isTrue);
    expect(PremiumAccountStatus.fromJson({'expiresAt': 'invalid'}).expiresAt,
        isNull);
  });

  testWidgets(
      'a failed status refresh cannot confirm deletion from cached state',
      (tester) async {
    final service = RefreshAccountService();
    await tester.pumpWidget(
        MaterialApp(home: AccountDevicePage(service: service, labels: labels)));
    await tester.pumpAndSettle();
    service.unavailable = true;
    final button = find.byKey(const ValueKey('delete-account'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.byType(AccountDeletionDialog), findsNothing);
    expect(service.deletions, 0);
    expect(find.text(labels.failed), findsOneWidget);
  });

  for (final sample in [
    status(expiry: DateTime.utc(2040, 12, 31)),
    status(),
    status(expiry: DateTime.utc(2020)),
    status(expiry: DateTime.utc(2040), pending: true),
    status(expiry: DateTime.utc(2040), premium: false),
  ]) {
    testWidgets(
        'expiry disclosure premium=${sample.isPremium} date=${sample.expiresAt} pending=${sample.subscriptionSyncPending}',
        (tester) async {
      var storeOpens = 0;
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Builder(
                  builder: (context) => TextButton(
                      onPressed: () => showDialog<bool>(
                          context: context,
                          builder: (_) => AccountDeletionDialog(
                              labels: labels,
                              status: sample,
                              manageSubscriptions: () => storeOpens++)),
                      child: const Text('Open'))))));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final paid = tester
          .widget<Text>(find.byKey(const ValueKey('deletion-paid-period')))
          .data!;
      if (sample.isPremium &&
          !sample.subscriptionSyncPending &&
          sample.expiresAt != null &&
          sample.expiresAt!.isAfter(DateTime.now())) {
        expect(paid, contains('2040'));
        expect(paid, isNot(contains('{date}')));
      } else {
        expect(paid, labels.expiryUnknown);
      }
      final manage = find.byKey(const ValueKey('deletion-manage'));
      await tester.ensureVisible(manage);
      await tester.tap(manage);
      await tester.pumpAndSettle();
      expect(storeOpens, 1);
      expect(find.byType(AccountDeletionDialog), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('deletion-keep')));
      await tester.pumpAndSettle();
      expect(find.byType(AccountDeletionDialog), findsNothing);
    });
  }

  for (final locale in AppLocalizations.supportedLocales) {
    for (final landscape in [false, true]) {
      testWidgets(
          '${locale.toLanguageTag()} deletion copy and buttons fit large text landscape=$landscape',
          (tester) async {
        final size = landscape ? const Size(740, 420) : const Size(320, 760);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        late AccountDeviceLabels translated;
        await design.show(tester, locale,
            Scaffold(body: Builder(builder: (context) {
          translated =
              AccountDeviceLabels.localized(AppLocalizations.of(context));
          return TextButton(
              onPressed: () => showDialog<bool>(
                  context: context,
                  builder: (_) => RepaintBoundary(
                      key: const ValueKey('deletion-locale-preview'),
                      child: AccountDeletionDialog(
                          labels: translated,
                          status: status(expiry: DateTime.utc(2040, 12, 31)),
                          manageSubscriptions: () {}))),
              child: const Text('Open'));
        })), scale: 1.8);
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(find.text(translated.subscriptionNotice), findsOneWidget);
        expect(find.text(translated.returnNotice), findsOneWidget);
        expect(
            tester
                .widget<Text>(
                    find.byKey(const ValueKey('deletion-paid-period')))
                .data,
            isNot(contains('{date}')));
        for (final key in [
          'deletion-keep',
          'deletion-manage',
          'deletion-continue'
        ]) {
          final button = find.byKey(ValueKey(key));
          await tester.ensureVisible(button);
          await tester.pumpAndSettle();
          expect(button.hitTestable(), findsOneWidget);
          final rect = tester.getRect(button);
          expect(rect.left, greaterThanOrEqualTo(0));
          expect(rect.right, lessThanOrEqualTo(size.width));
          expect(rect.height, greaterThanOrEqualTo(48));
          expect(tester.takeException(), isNull);
        }
        await saveLocalePreview(
            tester,
            find.byKey(const ValueKey('deletion-locale-preview')),
            'deletion-${locale.languageCode}-${landscape ? 'landscape' : 'portrait'}');
        final keep =
            tester.getRect(find.byKey(const ValueKey('deletion-keep')));
        final manage =
            tester.getRect(find.byKey(const ValueKey('deletion-manage')));
        final proceed =
            tester.getRect(find.byKey(const ValueKey('deletion-continue')));
        expect(manage.top, greaterThanOrEqualTo(keep.top));
        expect(proceed.width, greaterThanOrEqualTo(keep.width));
        if (manage.top != keep.top) {
          expect(manage.top, greaterThanOrEqualTo(keep.bottom));
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      });
    }
  }
}
