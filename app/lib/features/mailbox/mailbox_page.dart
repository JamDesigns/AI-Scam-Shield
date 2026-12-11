import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../i18n/app_localizations.dart';
import '../../design/shield_design.dart';
import 'mailbox_authorization.dart';
import 'mailbox_client.dart';
import 'mailbox_permissions_page.dart';
import 'yahoo_mailbox_client.dart';

export 'mailbox_client.dart' show SelectedMailboxEmail, MailboxProvider;

/// A session-scoped message selector, never a background mailbox monitor.
/// Returning bytes does not authorize an upload or an AI analysis.
class MailboxPage extends StatefulWidget {
  const MailboxPage(
      {super.key,
      this.client,
      this.authorization,
      this.enabled = MailboxConfig.enabled,
      this.googleReady = MailboxConfig.googleReady,
      this.microsoftReady = MailboxConfig.microsoftReady,
      this.microsoftClientId = MailboxConfig.microsoftClientId,
      this.yahooReady = MailboxConfig.yahooReady,
      this.yahooProcessingApproved = MailboxConfig.yahooProcessingApproved,
      this.yahooClientId = MailboxConfig.yahooClientId});

  final http.Client? client;
  final MailboxAuthorization? authorization;
  final bool enabled;
  final bool googleReady;
  final bool microsoftReady;
  final String microsoftClientId;
  final bool yahooReady;
  final bool yahooProcessingApproved;
  final String yahooClientId;

  @override
  State<MailboxPage> createState() => _MailboxPageState();
}

class _MailboxPageState extends State<MailboxPage> {
  MailboxClient? _mailbox;
  MailboxProvider? _provider;
  String? _token;
  String? _accountLabel;
  MailboxMessagePage? _page;
  String? _error;
  bool _busy = false;
  final _seenCursors = <String>{};

  bool _available(MailboxProvider provider) =>
      widget.enabled &&
      switch (provider) {
        MailboxProvider.gmail => widget.googleReady,
        MailboxProvider.microsoft => widget.microsoftReady &&
            MailboxConfig.validMicrosoftClientId(widget.microsoftClientId),
        MailboxProvider.yahoo => widget.yahooReady &&
            widget.yahooProcessingApproved &&
            MailboxConfig.validYahooClientId(widget.yahooClientId),
      };

  Future<void> _connect(MailboxProvider provider) async {
    if (_busy || !_available(provider)) return;
    final t = AppLocalizations.of(context);
    final agreed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(t.t('mailbox.permissionTitle')),
              content: SingleChildScrollView(
                  child: Text(t.t('mailbox.permissionNotice'))),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(t.t('mailbox.cancel'))),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(t.t('mailbox.continue'))),
              ],
            ));
    if (agreed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final token = await (widget.authorization ?? MailboxAuthorization())
          .authorize(provider,
              microsoftClientId: widget.microsoftClientId,
              yahooClientId: widget.yahooClientId);
      if (!mounted) return;
      _token = token;
      _provider = provider;
      _mailbox?.close();
      Future<String> tokenSource() async {
        final token = _token;
        if (token == null) {
          throw const MailboxException('authorization_required');
        }
        return token;
      }

      _mailbox = provider == MailboxProvider.yahoo
          ? YahooMailboxClient(tokenSource: tokenSource, client: widget.client)
          : MailboxClient(
              provider: provider,
              client: widget.client,
              tokenSource: tokenSource);
      _seenCursors.clear();
      _accountLabel = provider != MailboxProvider.microsoft
          ? await _mailbox!.profileEmail()
          : null;
      if (!mounted) return;
      final page = await _mailbox!.listMessages();
      if (!mounted) return;
      setState(() => _page = page);
    } catch (error) {
      _showError(error);
      _disconnect();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _next() async {
    final cursor = _page?.nextCursor;
    if (_busy || cursor == null || _mailbox == null) return;
    if (!_seenCursors.add(cursor)) {
      setState(() => _error = 'invalid_cursor');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final page = await _mailbox!.listMessages(cursor: cursor);
      if (mounted) setState(() => _page = page);
    } catch (error) {
      _seenCursors.remove(cursor);
      _showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _select(MailboxMessage message) async {
    if (_busy || _mailbox == null || _provider == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    Uint8List? bytes;
    try {
      bytes = await _mailbox!.fetchOriginal(message.id);
      if (!mounted) {
        bytes.fillRange(0, bytes.length, 0);
        return;
      }
      final selected = SelectedMailboxEmail(bytes: bytes, provider: _provider!);
      _disconnect();
      if (mounted) Navigator.of(context).pop(selected);
    } catch (error) {
      bytes?.fillRange(0, bytes.length, 0);
      _showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showError(Object error) {
    if (!mounted) return;
    final code =
        error is MailboxException ? error.code : 'provider_unavailable';
    if (code == 'mailbox_cancelled') return;
    if (code == 'authorization_required' || code == 'access_denied') {
      _disconnect();
    }
    setState(() => _error = code);
  }

  /// Forget only this page's connection; never revoke the app's Google scopes,
  /// sign out Firebase/Premium, alter history, or close the user's browser SSO.
  void _disconnect() {
    _token = null;
    _accountLabel = null;
    _mailbox?.close();
    _mailbox = null;
    _provider = null;
    _page = null;
    _seenCursors.clear();
  }

  @override
  void dispose() {
    _disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: readableAppBar(context, t.t('mailbox.open'), actions: [
        IconButton(
            tooltip: t.t('mailbox.permissions'),
            icon: const Icon(Icons.no_accounts_outlined),
            onPressed: _busy
                ? null
                : () {
                    setState(_disconnect);
                    Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => const MailboxPermissionsPage()));
                  }),
      ]),
      body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(16), children: [
        Text(t.t('mailbox.experimental')),
        const SizedBox(height: 12),
        if (_busy) const LinearProgressIndicator(),
        if (_error != null)
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(t.t(_error == 'authorization_required' ||
                      _error == 'access_denied'
                  ? 'mailbox.reconnect'
                  : _error == 'original_too_large'
                      ? 'mailbox.tooLarge'
                      : 'mailbox.failed'))),
        if (_provider == null) ...[
          Text(t.t('mailbox.chooseProvider')),
          const SizedBox(height: 8),
          for (final provider in MailboxProvider.values)
            ListTile(
              title: Text(switch (provider) {
                MailboxProvider.gmail => 'Gmail / Google Workspace',
                MailboxProvider.microsoft =>
                  'Outlook / Hotmail / Microsoft 365',
                MailboxProvider.yahoo => 'Yahoo Mail',
              }),
              subtitle: !_available(provider)
                  ? Text(t.t('mailbox.setupPending'))
                  : null,
              trailing: const Icon(Icons.chevron_right),
              enabled: !_busy && _available(provider),
              onTap: () => _connect(provider),
            ),
        ] else ...[
          Text(_accountLabel ?? t.t('mailbox.authorizedAccount')),
          Text(t.t(_provider == MailboxProvider.yahoo
              ? 'mailbox.chooseInbox'
              : 'mailbox.chooseMessage')),
          Text(t.t('mailbox.selectionNotice')),
          TextButton(
              onPressed: _busy ? null : () => setState(_disconnect),
              child: Text(t.t('mailbox.disconnect'))),
          if (_page?.messages.isEmpty == true) Text(t.t('mailbox.empty')),
          for (final message in _page?.messages ?? <MailboxMessage>[])
            ListTile(
              title: Text(
                  message.subject.isEmpty
                      ? t.t('mailbox.noSubject')
                      : message.subject,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
              subtitle: Text('${message.from}\n${message.date}',
                  maxLines: 3, overflow: TextOverflow.ellipsis),
              isThreeLine: true,
              enabled: !_busy,
              onTap: () => _select(message),
            ),
          if (_page?.nextCursor != null)
            OutlinedButton(
                onPressed: _busy ? null : _next,
                child: Text(t.t('mailbox.next'))),
        ],
      ])),
    );
  }
}
