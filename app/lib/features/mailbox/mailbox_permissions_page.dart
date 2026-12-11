import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../i18n/app_localizations.dart';
import '../../design/shield_design.dart';

/// No account lookup, permission registry or revocation callback is needed.
/// The user completes withdrawal directly with the provider. Opening its page
/// is deliberately never reported as a successful revocation.
class MailboxPermissionsPage extends StatefulWidget {
  const MailboxPermissionsPage({super.key, this.openExternal});

  final Future<bool> Function(Uri)? openExternal;

  @override
  State<MailboxPermissionsPage> createState() => _MailboxPermissionsPageState();
}

class _MailboxPermissionsPageState extends State<MailboxPermissionsPage> {
  bool _failed = false;

  Future<void> _open(String url) async {
    setState(() => _failed = false);
    try {
      final uri = Uri.parse(url);
      final opened = await (widget.openExternal?.call(uri) ??
          launchUrl(uri, mode: LaunchMode.externalApplication));
      if (!opened && mounted) setState(() => _failed = true);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: readableAppBar(context, t.t('mailbox.permissions')),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Text(t.t('mailbox.withdrawNotice')),
          const SizedBox(height: 16),
          OutlinedButton(
              onPressed: () =>
                  _open('https://myaccount.google.com/connections'),
              child: const Text('Google / Gmail')),
          OutlinedButton(
              onPressed: () => _open('https://account.live.com/consent/Manage'),
              child: const Text('Microsoft / Outlook.com / Hotmail')),
          OutlinedButton(
              onPressed: () => _open('https://myapps.microsoft.com/'),
              child: const Text('Microsoft 365 / Entra')),
          OutlinedButton(
              onPressed: () =>
                  _open('https://login.yahoo.com/account/security'),
              child: const Text('Yahoo Mail')),
          if (_failed) ...[
            const SizedBox(height: 16),
            Text(t.t('errors.unknown')),
          ],
        ]),
      ),
    );
  }
}
