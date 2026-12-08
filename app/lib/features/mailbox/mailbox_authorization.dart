import 'package:flutter/services.dart';

import 'mailbox_client.dart';

/// Experimental connection stays hidden until provider setup, policy review,
/// translations and real-device acceptance are complete. No credentials here.
abstract final class MailboxConfig {
  static const enabled = bool.fromEnvironment('MAILBOX_CONNECTIONS_ENABLED');
  static const googleReady = bool.fromEnvironment('MAILBOX_GOOGLE_READY');
  static const microsoftReady = bool.fromEnvironment('MAILBOX_MICROSOFT_READY');
  static const microsoftClientId =
      String.fromEnvironment('MAILBOX_MICROSOFT_CLIENT_ID');

  static bool isReady(MailboxProvider provider) =>
      enabled &&
      (provider == MailboxProvider.gmail
          ? googleReady
          : microsoftReady && validMicrosoftClientId(microsoftClientId));

  static bool validMicrosoftClientId(String value) => RegExp(
          r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
      .hasMatch(value);
}

class MailboxAuthorization {
  static const channel =
      MethodChannel('com.jamdesigns.scamshield/mailbox_authorization');

  Future<String> authorize(MailboxProvider provider,
      {String microsoftClientId = MailboxConfig.microsoftClientId}) async {
    if (provider == MailboxProvider.microsoft &&
        !MailboxConfig.validMicrosoftClientId(microsoftClientId)) {
      throw const MailboxException('mailbox_not_configured');
    }
    try {
      final result = await channel.invokeMapMethod<String, dynamic>(
        provider == MailboxProvider.gmail
            ? 'authorizeGoogle'
            : 'authorizeMicrosoft',
        provider == MailboxProvider.microsoft
            ? {'clientId': microsoftClientId}
            : null,
      );
      final token = result?['accessToken'];
      if (token is! String ||
          token.isEmpty ||
          token.length > 16384 ||
          RegExp(r'[\x00-\x20\x7f]').hasMatch(token)) {
        throw const MailboxException('authorization_required');
      }
      return token;
    } on PlatformException catch (error) {
      const safe = {
        'mailbox_busy',
        'mailbox_cancelled',
        'mailbox_not_configured',
        'mailbox_authorization_failed',
        'mailbox_scope_denied',
        'mailbox_disposed',
      };
      throw MailboxException(safe.contains(error.code)
          ? error.code
          : 'mailbox_authorization_failed');
    } on MissingPluginException {
      throw const MailboxException('mailbox_not_configured');
    }
  }
}
