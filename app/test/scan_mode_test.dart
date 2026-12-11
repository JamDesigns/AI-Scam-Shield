import 'dart:convert';
import 'dart:io';
import 'locale_preview.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:scam_shield_mvp/core/app_platform.dart';
import 'package:scam_shield_mvp/design/shield_design.dart';
import 'package:scam_shield_mvp/features/mailbox/mailbox_authorization.dart';
import 'package:scam_shield_mvp/features/scan/scan_mode_selector.dart';
import 'package:scam_shield_mvp/features/scan/scan_page.dart';
import 'package:scam_shield_mvp/i18n/app_localizations.dart';
import 'package:scam_shield_mvp/i18n/locale_delegates.dart';

import 'all_locales_widgets_test.dart' show pumpLocalizedApp;

const _locale = Locale('en', 'GB');

Widget localized(Widget home, {Locale locale = _locale, double scale = 1}) =>
    MaterialApp(
      theme: Platform.environment['SHIELD_PREVIEW_FONTS'] == null
          ? ShieldDesign.theme
          : ShieldDesign.theme.copyWith(
              textTheme:
                  ShieldDesign.theme.textTheme.apply(fontFamily: 'Roboto'),
              primaryTextTheme: ShieldDesign.theme.primaryTextTheme
                  .apply(fontFamily: 'Roboto')),
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: appLocalizationDelegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: RepaintBoundary(
            key: const ValueKey('scan-locale-preview'), child: child!),
      ),
      home: home,
    );

Future<void> withScanPage(WidgetTester tester, Future<void> Function() verify,
    {Locale locale = _locale, double scale = 1}) async {
  final client = MockClient((request) async => http.Response(
      request.url.path == '/usage/week'
          ? '{"isPremium":false,"weeklyRemaining":10,"aiWeeklyRemaining":1,"totalWeeklyRemaining":11,"nextAnalysisUsesAi":true}'
          : '{"isPremium":false,"linked":false}',
      200));
  await http.runWithClient(() async {
    await pumpLocalizedApp(tester, locale,
        localized(const ScanPage(), locale: locale, scale: scale));
    try {
      final account =
          find.widgetWithIcon(IconButton, Icons.manage_accounts_outlined);
      for (var i = 0;
          i < 30 && tester.widget<IconButton>(account).onPressed == null;
          i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.widget<IconButton>(account).onPressed, isNotNull,
          reason:
              'Finish the mocked session and quota bootstrap before testing.');
      await verify();
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    }
  }, () => client);
  client.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadLocalePreviewFonts);
  const secure = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  const recognizer = MethodChannel('google_mlkit_text_recognizer');

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
        secure,
        (call) async => call.method == 'read'
            ? jsonEncode({
                'deviceId': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
                'accessToken': 'test-token-of-at-least-thirty-two-characters',
                'timeZone': 'UTC',
              })
            : null);
    messenger.setMockMethodCallHandler(recognizer, (_) async => null);
    messenger.setMockMethodCallHandler(AppPlatform.channel, (_) async => null);
  });
  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in [secure, recognizer, AppPlatform.channel]) {
      messenger.setMockMethodCallHandler(channel, null);
    }
  });

  testWidgets(
      'only selected controls appear and the text draft survives all modes',
      (tester) async {
    tester.view.physicalSize = const Size(390, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await withScanPage(tester, () async {
      const draft = 'Keep this unfinished message while I check an image.';
      final input = find.byKey(const ValueKey('scan-text-input'));
      expect(input, findsOneWidget);
      expect(find.byKey(const ValueKey('scan-image-pick')), findsNothing);
      expect(find.byKey(const ValueKey('scan-video-pick')), findsNothing);
      expect(find.byKey(const Key('email-pick')), findsNothing);
      await tester.enterText(input, draft);
      for (final mode in [ScanMode.image, ScanMode.video, ScanMode.email]) {
        await tester.tap(find.byKey(ValueKey('scan-mode-${mode.name}')));
        await tester.pumpAndSettle();
        expect(input, findsNothing);
        expect(find.byKey(const ValueKey('scan-image-pick')),
            mode == ScanMode.image ? findsOneWidget : findsNothing);
        expect(find.byKey(const ValueKey('scan-video-pick')),
            mode == ScanMode.video ? findsOneWidget : findsNothing);
        expect(find.byKey(const Key('email-pick')),
            mode == ScanMode.email ? findsOneWidget : findsNothing);
        expect(
            find.byKey(const Key('mailbox-connect')),
            mode == ScanMode.email && MailboxConfig.enabled
                ? findsOneWidget
                : findsNothing);
        expect(tester.takeException(), isNull);
      }
      await tester.tap(find.byKey(const ValueKey('scan-mode-text')));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(input).controller!.text, draft);
      expect(find.byKey(const Key('email-pick')), findsNothing);
    });
  });

  testWidgets(
      'mode selector stays below the introduction while content scrolls',
      (tester) async {
    tester.view.physicalSize = const Size(390, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await withScanPage(tester, () async {
      final premium = find.byKey(const ValueKey('scan-premium-menu'));
      expect(premium.hitTestable(), findsOneWidget);
      final premiumRect = tester.getRect(premium);
      expect(premiumRect.bottom,
          lessThanOrEqualTo(tester.getRect(find.byType(AppBar)).bottom));
      final selector = find.byType(ScanModeSelector);
      final initial = tester.getRect(selector);
      expect(tester.getRect(find.text('Check before you trust')).bottom,
          lessThan(initial.top));
      expect(
          tester
              .getRect(find.text(
                  'Analyse text, links, images, videos and emails for signs of scams.'))
              .bottom,
          lessThan(initial.top));
      expect(initial.top,
          greaterThanOrEqualTo(tester.getRect(find.byType(AppBar)).bottom));
      final scroll = find.byType(CustomScrollView);
      await tester.drag(scroll, const Offset(0, -700));
      await tester.pumpAndSettle();
      expect(
          tester
              .state<ScrollableState>(find
                  .descendant(of: scroll, matching: find.byType(Scrollable))
                  .first)
              .position
              .pixels,
          greaterThan(0));
      expect(tester.getRect(selector).top,
          tester.getRect(find.byType(AppBar)).bottom + 8);
      final pinned = tester.getRect(selector);
      await tester.drag(scroll, const Offset(0, -100));
      await tester.pumpAndSettle();
      expect(tester.getRect(selector), pinned);
      expect(tester.getRect(premium), premiumRect);
      expect(premium.hitTestable(), findsOneWidget);
      for (final mode in ScanMode.values) {
        expect(find.byKey(ValueKey('scan-mode-${mode.name}')).hitTestable(),
            findsOneWidget);
      }
      await tester.tap(find.byKey(const ValueKey('scan-mode-image')));
      await tester.pumpAndSettle();
      // The short viewport can require scrolling to reach the new mode's
      // controls, especially with Flutter's wider default test font.
      await tester.ensureVisible(find.byKey(const ValueKey('scan-image-pick')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('scan-image-pick')).hitTestable(),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  for (final narrow in [false, true]) {
    testWidgets(
        narrow
            ? 'all locales keep four full labels in adaptive rows at 320px and large text'
            : 'all locales use one selector row when the labels fit',
        (tester) async {
      tester.view.physicalSize = Size(narrow ? 320 : 1000, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final locale in AppLocalizations.supportedLocales) {
        ScanMode? changed;
        await pumpLocalizedApp(
            tester,
            locale,
            localized(
                Scaffold(
                    body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: ScanModeSelector(
                      selected: ScanMode.text,
                      onChanged: (mode) => changed = mode),
                )),
                locale: locale,
                scale: narrow ? 1.8 : 1));
        final positions = <double>{};
        final translations =
            AppLocalizations.of(tester.element(find.byType(ScanModeSelector)));
        for (final mode in ScanMode.values) {
          final button = find.byKey(ValueKey('scan-mode-${mode.name}'));
          final rect = tester.getRect(button);
          positions.add(rect.top);
          expect(rect.left, greaterThanOrEqualTo(16));
          expect(rect.right,
              lessThanOrEqualTo(tester.view.physicalSize.width - 16));
          expect(rect.height, greaterThanOrEqualTo(48));
          expect(
              find.descendant(
                  of: button,
                  matching:
                      find.text(translations.t('scan.mode.${mode.name}'))),
              findsOneWidget);
          expect(button.hitTestable(), findsOneWidget);
          await tester.tap(button);
          expect(changed, mode);
        }
        expect(positions.length, narrow ? anyOf(2, 4) : equals(1),
            reason: locale.toLanguageTag());
        expect(tester.takeException(), isNull, reason: locale.toLanguageTag());
      }
    });
  }
  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets(
        '${locale.toLanguageTag()} full scan page fits at 320px with large text',
        (tester) async {
      tester.view.physicalSize = const Size(320, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await withScanPage(tester, () async {
        await tester.scrollUntilVisible(find.byType(ScanModeSelector), 120,
            scrollable: find
                .descendant(
                    of: find.byType(CustomScrollView),
                    matching: find.byType(Scrollable))
                .first);
        await tester.pumpAndSettle();
        final rect = tester.getRect(find.byType(ScanModeSelector));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(320));
        await saveLocalePreview(
            tester,
            find.byKey(const ValueKey('scan-locale-preview')),
            'scan-${locale.languageCode}');
        for (final mode in ScanMode.values) {
          expect(find.byKey(ValueKey('scan-mode-${mode.name}')).hitTestable(),
              findsOneWidget);
        }
        expect(find.byKey(const ValueKey('scan-premium-menu')).hitTestable(),
            findsOneWidget);
        expect(tester.takeException(), isNull);
      }, locale: locale, scale: 1.8);
    });
  }
}
