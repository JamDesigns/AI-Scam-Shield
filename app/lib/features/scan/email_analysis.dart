import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../i18n/app_localizations.dart';
import 'scan_models.dart';

/// Evidence is text only. Email HTML and external URLs are never rendered/opened.
class EmailAnalysisResult {
  EmailAnalysisResult(this.assessment, this.evidence);
  final ScanResult assessment;
  final Map<String, dynamic> evidence;
  static const maxBytes = 5 * 1024 * 1024;
  static const authenticationHelpUrl =
      'https://support.google.com/mail/answer/180707';
  Map<String, dynamic> get authentication => evidence['authentication'] is Map
      ? Map<String, dynamic>.from(evidence['authentication'] as Map)
      : const {};
  bool get hasAuthentication => authentication.isNotEmpty;
  factory EmailAnalysisResult.fromJson(Map<String, dynamic> json) =>
      EmailAnalysisResult(
          ScanResult.fromJson(json),
          json['email'] is Map
              ? Map<String, dynamic>.from(json['email'] as Map)
              : const {});
  String text(String key) =>
      evidence[key] is String ? evidence[key] as String : '';
  List<String> strings(String key) => evidence[key] is List
      ? (evidence[key] as List).whereType<String>().toList()
      : const [];
  List<Map<String, dynamic>> objects(String key) => evidence[key] is List
      ? (evidence[key] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList()
      : const [];
}

class EmailUploadDialog extends StatelessWidget {
  const EmailUploadDialog(
      {super.key, required this.fileName, required this.size});
  final String fileName;
  final int size;
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(t.t('email.previewTitle')),
      content: SingleChildScrollView(
          child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${t.t('email.file')}: $fileName'),
          Text('${t.t('email.size')}: ${(size / 1024).toStringAsFixed(1)} KB'),
          const SizedBox(height: 16),
          Text(t.t('email.processingNotice')),
          const SizedBox(height: 8),
          Text(t.t('email.auth.dnsNotice')),
        ],
      )),
      actions: [
        TextButton(
            key: const Key('email-cancel'),
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.t('email.cancel'))),
        FilledButton(
            key: const Key('email-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(t.t('email.confirm'))),
      ],
    );
  }
}

class EmailEvidenceCard extends StatelessWidget {
  const EmailEvidenceCard({super.key, required this.result});
  final EmailAnalysisResult result;
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    Widget heading(String key) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 4),
        child: Text(t.t(key), style: Theme.of(context).textTheme.titleSmall));
    const knownLimitations = {
      'headers_not_verified',
      'links_not_visited',
      'styles_not_fully_evaluated',
      'attachments_not_analyzed',
      'encrypted_content_not_analyzed',
      'nested_message_not_analyzed',
      'unsupported_content_not_analyzed',
      'content_truncated'
    };
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.t('email.scope'),
                    style: Theme.of(context).textTheme.titleLarge),
                // This scope warning is unconditional, even when optional evidence is absent.
                if (result.hasAuthentication)
                  EmailAuthenticationDetails(result: result)
                else
                  Text(t.t('email.limitation.headers_not_verified')),
                for (final entry in {
                  'subject': 'email.subject',
                  'from': 'email.from',
                  'replyTo': 'email.replyTo'
                }.entries)
                  if (result.text(entry.key).isNotEmpty) ...[
                    heading(entry.value),
                    SelectableText(result.text(entry.key))
                  ],
                if (result.objects('links').isNotEmpty) heading('email.links'),
                for (final link in result.objects('links')) ...[
                  SelectableText(
                      '${link['label'] is String ? link['label'] : ''}\n${link['url'] is String ? link['url'] : ''}'),
                  if (link['mismatch'] == true) Text(t.t('email.linkMismatch')),
                  const SizedBox(height: 8),
                ],
                if (result.strings('hiddenText').isNotEmpty)
                  heading('email.hiddenText'),
                for (final text in result.strings('hiddenText'))
                  SelectableText(text),
                if (result.objects('attachments').isNotEmpty)
                  heading('email.attachments'),
                for (final attachment in result.objects('attachments'))
                  Text(
                      '${attachment['filename'] is String ? attachment['filename'] : ''} — ${t.t('email.notAnalyzed')}'),
                heading('email.limitations'),
                for (final limitation in result.strings('limitations'))
                  Text(knownLimitations.contains(limitation)
                      ? t.t('email.limitation.$limitation')
                      : t.t('email.scope')),
              ],
            )));
  }
}

/// Only the fixed Google help URL is actionable; message URLs remain inert.
class EmailAuthenticationDetails extends StatelessWidget {
  const EmailAuthenticationDetails({super.key, required this.result});
  final EmailAnalysisResult result;
  static const statuses = {
    'pass',
    'fail',
    'softfail',
    'neutral',
    'none',
    'temperror',
    'permerror',
    'not_verifiable'
  };
  static const sources = {'dns_signature', 'signed_provider', 'unavailable'};
  static const limitations = {
    'smtp_context_unavailable',
    'partial_signature_coverage',
    'authentication_limits',
    'authentication_unavailable',
    'dmarc_incomplete'
  };
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final authentication = result.authentication;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text(t.t('email.auth.title'),
            style: Theme.of(context).textTheme.titleMedium),
        for (final method in ['spf', 'dkim', 'dmarc']) ...[
          const SizedBox(height: 8),
          Builder(builder: (context) {
            final check = authentication[method] is Map
                ? authentication[method] as Map
                : const {};
            final code = statuses.contains(check['status'])
                ? check['status'] as String
                : 'not_verifiable';
            final source = sources.contains(check['source'])
                ? check['source'] as String
                : 'unavailable';
            return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      '${method.toUpperCase()}: ${t.t('email.auth.status.$code')}'),
                  Text(t.t('email.auth.source.$source'),
                      style: Theme.of(context).textTheme.bodySmall),
                ]);
          }),
        ],
        const SizedBox(height: 12),
        Text(t.t('email.auth.caution')),
        if (authentication['limitations'] is List)
          for (final limit in authentication['limitations'] as List)
            if (limitations.contains(limit))
              Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(t.t('email.auth.limitation.$limit'))),
        TextButton.icon(
          key: const Key('email-auth-google-help'),
          onPressed: () async {
            await launchUrl(
                Uri.parse(EmailAnalysisResult.authenticationHelpUrl),
                mode: LaunchMode.externalApplication);
          },
          icon: const Icon(Icons.open_in_new, size: 18),
          label: Text(t.t('email.auth.googleHelp')),
        ),
        const SelectableText(EmailAnalysisResult.authenticationHelpUrl),
      ],
    );
  }
}
