import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:scam_shield_mvp/i18n/app_localizations.dart';

void main() {
  final english = jsonDecode(File('assets/i18n/en.json').readAsStringSync())
      as Map<String, dynamic>;
  const disclosures = [
    'email.processingNotice',
    'email.scope',
    'email.linkMismatch',
    'errors.emailTooLarge',
    'errors.emailInvalid',
    'errors.emailProcessingFailed',
    'email.limitation.headers_not_verified',
    'email.limitation.links_not_visited',
    'email.limitation.styles_not_fully_evaluated',
    'email.limitation.attachments_not_analyzed',
    'email.limitation.encrypted_content_not_analyzed',
    'email.limitation.nested_message_not_analyzed',
    'email.limitation.unsupported_content_not_analyzed',
    'email.limitation.content_truncated',
    'email.auth.title',
    'email.auth.caution',
    'email.auth.googleHelp',
    'email.auth.dnsNotice',
    'email.auth.status.not_verifiable',
    'email.auth.source.dns_signature',
    'email.auth.source.signed_provider',
    'email.auth.source.unavailable',
    'email.auth.limitation.smtp_context_unavailable',
    'email.auth.limitation.partial_signature_coverage',
    'email.auth.limitation.authentication_limits',
    'email.auth.limitation.authentication_unavailable',
    'email.auth.limitation.dmarc_incomplete',
  ];
  for (final locale in AppLocalizations.supportedLocales) {
    test(
        '${locale.languageCode} explicitly translates email consent and limits',
        () {
      final catalog = jsonDecode(File('assets/i18n/${locale.languageCode}.json')
          .readAsStringSync()) as Map<String, dynamic>;
      for (final key in disclosures) {
        expect(catalog[key], isA<String>(), reason: key);
        expect((catalog[key] as String).trim(), isNotEmpty, reason: key);
        if (locale.languageCode != 'en') {
          expect(catalog[key], isNot(english[key]),
              reason: '${locale.languageCode}: untranslated $key');
        }
      }
      expect(catalog['errors.emailTooLarge'], contains('5 MiB'));
      expect(catalog['email.limitation.headers_not_verified'],
          contains('SPF/DKIM'));
    });
  }
}
