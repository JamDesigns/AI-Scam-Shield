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
  static const yahooReady = bool.fromEnvironment('MAILBOX_YAHOO_READY');
  static const yahooProcessingApproved =
      bool.fromEnvironment('MAILBOX_YAHOO_PROCESSING_APPROVED');
  static const yahooClientId =
      String.fromEnvironment('MAILBOX_YAHOO_CLIENT_ID');

  static bool validYahooClientId(String value) =>
      RegExp(r'^[A-Za-z0-9._~-]{8,2048}$').hasMatch(value);

  static bool isReady(MailboxProvider provider) =>
      enabled &&
      switch (provider) {
        MailboxProvider.gmail => googleReady,
        MailboxProvider.microsoft =>
          microsoftReady && validMicrosoftClientId(microsoftClientId),
        MailboxProvider.yahoo => yahooReady &&
            yahooProcessingApproved &&
            validYahooClientId(yahooClientId),
      };

  static bool validMicrosoftClientId(String value) => RegExp(
          r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
      .hasMatch(value);
}

class MailboxAuthorization {
  static const channel =
      MethodChannel('com.jamdesigns.scamshield/mailbox_authorization');

  Future<String> authorize(MailboxProvider provider,
      {String microsoftClientId = MailboxConfig.microsoftClientId,
      String yahooClientId = MailboxConfig.yahooClientId}) async {
    if (provider == MailboxProvider.microsoft &&
        !MailboxConfig.validMicrosoftClientId(microsoftClientId)) {
      throw const MailboxException('mailbox_not_configured');
    }
    if (provider == MailboxProvider.yahoo &&
        !MailboxConfig.validYahooClientId(yahooClientId)) {
      throw const MailboxException('mailbox_not_configured');
    }
    try {
      final result = await channel.invokeMapMethod<String, dynamic>(
        switch (provider) {
          MailboxProvider.gmail => 'authorizeGoogle',
          MailboxProvider.microsoft => 'authorizeMicrosoft',
          MailboxProvider.yahoo => 'authorizeYahoo',
        },
        switch (provider) {
          MailboxProvider.gmail => null,
          MailboxProvider.microsoft => {'clientId': microsoftClientId},
          MailboxProvider.yahoo => {'clientId': yahooClientId},
        },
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
