import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scam_shield_mvp/features/scan/email_analysis.dart';
import 'package:scam_shield_mvp/design/shield_design.dart';
import 'package:scam_shield_mvp/i18n/app_localizations.dart';
import 'package:scam_shield_mvp/i18n/locale_delegates.dart';
import 'all_locales_widgets_test.dart' show pumpLocalizedApp;
import 'locale_preview.dart' show loadLocalePreviewFonts;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadLocalePreviewFonts);
  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets(
        '${locale.languageCode} wraps authentication results and conclusions on a narrow phone',
        (tester) async {
      tester.view.physicalSize = const Size(640, 1440);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final result = EmailAnalysisResult.fromJson({
        'email': {
          'authentication': {
            'spf': {'status': 'pass', 'source': 'signed_provider'},
            'dkim': {'status': 'fail', 'source': 'dns_signature'},
            'dmarc': {'status': 'not_verifiable', 'source': 'unavailable'},
            'helpUrl': 'https://untrusted.invalid',
            'limitations': [
              'smtp_context_unavailable',
              'partial_signature_coverage',
              'authentication_limits',
              'authentication_unavailable',
              'dmarc_incomplete'
            ]
          }
        }
      });
      const captureKey = Key('email-auth-capture');
      await pumpLocalizedApp(
          tester,
          locale,
          MaterialApp(
            theme: ShieldDesign.theme.copyWith(
                textTheme:
                    ShieldDesign.theme.textTheme.apply(fontFamily: 'Roboto'),
                primaryTextTheme: ShieldDesign.theme.primaryTextTheme
                    .apply(fontFamily: 'Roboto')),
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: appLocalizationDelegates,
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(1.3)),
                child: child!),
            home: Scaffold(
                body: SingleChildScrollView(
                    child: RepaintBoundary(
                        key: captureKey,
                        child: EmailEvidenceCard(result: result)))),
          ));
      final t =
          AppLocalizations.of(tester.element(find.byType(EmailEvidenceCard)));
      expect(find.text(t.t('email.auth.caution')), findsOneWidget);
      expect(
          find.text('SPF: ${t.t('email.auth.status.pass')}'), findsOneWidget);
      expect(
          find.text('DKIM: ${t.t('email.auth.status.fail')}'), findsOneWidget);
      expect(find.text('DMARC: ${t.t('email.auth.status.not_verifiable')}'),
          findsOneWidget);
      expect(find.text('https://untrusted.invalid'), findsNothing);
      await tester
          .ensureVisible(find.byKey(const Key('email-auth-google-help')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      if (const bool.fromEnvironment('EMAIL_AUTH_SCREENSHOTS')) {
        await tester.runAsync(() async {
          final boundary = tester
              .renderObject<RenderRepaintBoundary>(find.byKey(captureKey));
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File(
              '../local-validation/outputs/email-auth-ui-20261211/${locale.languageCode}.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    });
  }
}
