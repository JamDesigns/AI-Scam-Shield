import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/premium_account_service.dart';
import '../../i18n/app_localizations.dart';
import '../../design/shield_design.dart';

/// Labels are supplied from the app's localization catalogue, never provider-generated.
class AccountDeviceLabels {
  factory AccountDeviceLabels.localized(AppLocalizations t) =>
      AccountDeviceLabels(
        title: t.t('account.title'),
        signInGoogle: t.t('account.signInGoogle'),
        restore: t.t('premium.restore'),
        activate: t.t('account.activate'),
        confirmTitle: t.t('account.confirmTitle'),
        confirmMessage: t.t('account.confirmMessage'),
        cancel: t.t('account.cancel'),
        confirm: t.t('account.confirm'),
        active: t.t('account.active'),
        inactive: t.t('account.inactive'),
        notLinked: t.t('account.notLinked'),
        failed: t.t('account.failed'),
        success: t.t('account.success'),
        deleteAccount: t.t('account.delete'),
        deleteMessage: t.t('account.deleteMessage'),
        deleteAccepted: t.t('account.deleteAccepted'),
        manageSubscriptions: t.t('account.manageSubscriptions'),
        cancelRenewal: t.t('account.cancelRenewal'),
        keepAccount: t.t('account.keep'),
        continueDeletion: t.t('account.deleteContinue'),
        subscriptionNotice: t.t('account.deleteSubscriptionNotice'),
        returnNotice: t.t('account.deleteReturnNotice'),
        paidUntil: t.t('account.paidUntil'),
        expiryUnknown: t.t('account.expiryUnknown'),
        deletionHelp: t.t('account.deletionHelp'),
      );
  const AccountDeviceLabels(
      {required this.title,
      required this.signInGoogle,
      required this.restore,
      required this.activate,
      required this.confirmTitle,
      required this.confirmMessage,
      required this.cancel,
      required this.confirm,
      required this.active,
      required this.inactive,
      required this.notLinked,
      required this.failed,
      required this.success,
      this.deleteAccount = 'Delete account',
      this.deleteMessage =
          'Permanently delete your AI Scam Shield account and associated history on every linked phone? Google Play subscriptions are not cancelled. Cancel your subscription separately to stop future charges. You will verify your Google identity before deletion is requested.',
      this.deleteAccepted =
          'Deletion requested. All linked sessions have been revoked. Server processing continues if you close the app.',
      this.manageSubscriptions = 'Manage Google Play subscription',
      this.cancelRenewal = 'Cancel renewal',
      this.keepAccount = 'Keep account',
      this.continueDeletion = 'Continue with deletion',
      this.subscriptionNotice =
          'Cancelling renewal keeps Premium until the paid period ends. Requesting account deletion closes all linked sessions immediately; it does not cancel renewal or request a refund.',
      this.returnNotice =
          'If you return, deleted data cannot be recovered. Any remaining purchase must be restored and verified separately.',
      this.paidUntil = 'Premium is paid through {date}.',
      this.expiryUnknown =
          'Check your paid period and renewal status in Google Play. We cannot confirm the end date here.',
      this.deletionHelp = 'Account deletion help'});
  final String deleteAccount,
      deleteMessage,
      deleteAccepted,
      manageSubscriptions,
      keepAccount,
      cancelRenewal,
      continueDeletion,
      subscriptionNotice,
      returnNotice,
      paidUntil,
      expiryUnknown,
      deletionHelp;
  final String title,
      signInGoogle,
      restore,
      activate,
      confirmTitle,
      confirmMessage,
      cancel,
      confirm,
      active,
      inactive,
      notLinked,
      failed,
      success;
}

class AccountDevicePage extends StatefulWidget {
  const AccountDevicePage(
      {super.key, required this.service, required this.labels, this.onChanged});
  final PremiumAccountService service;
  final AccountDeviceLabels labels;
  final VoidCallback? onChanged;
  @override
  State<AccountDevicePage> createState() => _AccountDevicePageState();
}

class _AccountDevicePageState extends State<AccountDevicePage> {
  PremiumAccountStatus? _status;
  bool _busy = false;
  String? _notice;

  Future<void> _delete() async {
    final l = widget.labels;
    // Re-read the server's entitlement before explaining any paid time remaining.
    // A failed refresh never falls back to an old date or triggers deletion.
    await _run(widget.service.status, notify: false);
    if (!mounted || _status == null || _notice != null) return;
    if (!_status!.deletionAvailable || !_status!.linked) {
      setState(() => _notice = l.failed);
      return;
    }
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AccountDeletionDialog(
              labels: l,
              status: _status!,
              manageSubscriptions: () => _external(
                  'https://play.google.com/store/account/subscriptions?package=com.jamdesigns.scamshield'),
            ));
    if (confirmed != true || !mounted || _busy) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      await widget.service.requestDeletion(confirmed: true);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = null;
      });
      await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
                  title: Text(l.deleteAccount),
                  content: Text(l.deleteAccepted),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(l.confirm)),
                  ]));
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _notice = l.failed;
        });
      }
    }
  }

  Future<void> _external(String url) async {
    try {
      if (!await launchUrl(Uri.parse(url),
          mode: LaunchMode.externalApplication)) {
        throw StateError('unavailable');
      }
    } catch (_) {
      if (mounted) setState(() => _notice = widget.labels.failed);
    }
  }

  @override
  void initState() {
    super.initState();
    _run(widget.service.status, notify: false);
  }

  Future<void> _run(Future<PremiumAccountStatus> Function() operation,
      {bool notify = true}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      final status = await operation();
      if (!mounted) return;
      setState(() {
        _status = status;
        _notice = notify ? widget.labels.success : null;
      });
      if (notify) widget.onChanged?.call();
    } catch (error) {
      if (mounted) {
        setState(() {
          _notice = widget.labels.failed;
          if (kDebugMode && error is AccountStepException) {
            _notice = '${widget.labels.failed} [${error.stage}: ${error.code}]';
          }
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _activate() async {
    final l = widget.labels;
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: Text(l.confirmTitle),
                content: Text(l.confirmMessage),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(l.cancel)),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(l.confirm)),
                ]));
    if (confirmed == true && mounted) {
      await _run(() => widget.service.activate(confirmed: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.labels;
    return Scaffold(
        appBar: readableAppBar(context, l.title),
        body: SafeArea(
            child: ListView(padding: const EdgeInsets.all(20), children: [
          Text(_status?.linked != true
              ? l.notLinked
              : _status!.activeOnThisDevice
                  ? l.active
                  : l.inactive),
          const SizedBox(height: 20),
          if (_status?.linked != true)
            FilledButton.icon(
                onPressed:
                    _busy ? null : () => _run(widget.service.signInGoogle),
                icon: const Icon(Icons.account_circle_outlined),
                label: Text(l.signInGoogle)),
          const SizedBox(height: 12),
          OutlinedButton(
              onPressed: _busy ? null : () => _run(widget.service.restore),
              child: Text(l.restore)),
          const SizedBox(height: 12),
          if (_status?.activeOnThisDevice != true)
            FilledButton(
                key: const ValueKey('activate-account-phone'),
                onPressed: _busy || _status?.linked != true ? null : _activate,
                child: Text(l.activate)),
          if (_busy)
            const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator())),
          if (_status?.linked == true) ...[
            const Divider(),
            TextButton(
                onPressed: _busy
                    ? null
                    : () => _external(
                        'https://play.google.com/store/account/subscriptions?package=com.jamdesigns.scamshield'),
                child: Text(l.manageSubscriptions)),
            OutlinedButton.icon(
                key: const ValueKey('delete-account'),
                onPressed: !_busy && _status?.deletionAvailable == true
                    ? _delete
                    : null,
                icon: const Icon(Icons.delete_forever_outlined),
                label: Text(l.deleteAccount)),
          ],
          TextButton(
              onPressed: _busy
                  ? null
                  : () => _external(
                      'https://jamdesigns.github.io/AI-Scam-Shield/delete-account.html'),
              child: Text(l.deletionHelp)),
          if (_notice != null)
            Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(_notice!, semanticsLabel: _notice)),
        ])));
  }
}

/// All copy and actions scroll together, including on small landscape displays.
/// No store action is conflated with accepting an account deletion request.
class AccountDeletionDialog extends StatelessWidget {
  const AccountDeletionDialog(
      {super.key,
      required this.labels,
      required this.status,
      required this.manageSubscriptions});
  final AccountDeviceLabels labels;
  final PremiumAccountStatus status;
  final VoidCallback manageSubscriptions;

  @override
  Widget build(BuildContext context) {
    final l = labels;
    final expiry = status.expiresAt;
    final paid = status.isPremium &&
        !status.subscriptionSyncPending &&
        expiry != null &&
        expiry.isAfter(DateTime.now());
    final date = paid
        ? MaterialLocalizations.of(context).formatFullDate(expiry.toLocal())
        : null;
    final contentWidth = (MediaQuery.sizeOf(context).width -
                MediaQuery.paddingOf(context).horizontal -
                32)
            .clamp(120, 560)
            .toDouble() -
        40;
    var widestWord = 0.0;
    for (final label in [l.keepAccount, l.cancelRenewal]) {
      for (final word in label.split(RegExp(r'\s+'))) {
        final painter = TextPainter(
          text: TextSpan(
              text: word, style: Theme.of(context).textTheme.labelLarge),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        if (painter.width > widestWord) widestWord = painter.width;
        painter.dispose();
      }
    }
    final twoColumns = contentWidth >= (widestWord + 24) * 2 + 8;
    final actionWidth = twoColumns ? (contentWidth - 8) / 2 : contentWidth;
    final style = OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48), padding: const EdgeInsets.all(12));
    return AlertDialog(
      insetPadding: const EdgeInsets.all(16),
      contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      title: Text(l.deleteAccount),
      scrollable: true,
      content: SizedBox(
          width: contentWidth,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.deleteMessage),
              const SizedBox(height: 12),
              Text(
                  date != null
                      ? l.paidUntil.replaceAll('{date}', date)
                      : l.expiryUnknown,
                  key: const ValueKey('deletion-paid-period')),
              const SizedBox(height: 12),
              Text(l.subscriptionNotice),
              const SizedBox(height: 12),
              Text(l.returnNotice),
              const SizedBox(height: 20),
              Wrap(spacing: 8, runSpacing: 8, children: [
                SizedBox(
                    width: actionWidth,
                    child: OutlinedButton(
                        key: const ValueKey('deletion-keep'),
                        style: style,
                        onPressed: () => Navigator.pop(context, false),
                        child:
                            Text(l.keepAccount, textAlign: TextAlign.center))),
                SizedBox(
                    width: actionWidth,
                    child: OutlinedButton(
                        key: const ValueKey('deletion-manage'),
                        style: style,
                        onPressed: manageSubscriptions,
                        child: Text(l.cancelRenewal,
                            textAlign: TextAlign.center))),
                SizedBox(
                    width: contentWidth,
                    child: FilledButton(
                        key: const ValueKey('deletion-continue'),
                        style: FilledButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            padding: const EdgeInsets.all(12)),
                        onPressed: () => Navigator.pop(context, true),
                        child: Text(l.continueDeletion,
                            textAlign: TextAlign.center))),
              ]),
            ],
          )),
    );
  }
}
