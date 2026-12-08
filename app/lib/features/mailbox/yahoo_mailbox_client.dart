import 'dart:async';

import 'package:flutter/services.dart';

import 'mailbox_client.dart';

/// Yahoo uses IMAP OAuth2 rather than the Gmail/Graph REST endpoints.
/// The native transport receives credentials only for the current operation.
class YahooMailboxClient extends MailboxClient {
  YahooMailboxClient({required super.tokenSource, super.client})
      : _tokenSource = tokenSource,
        super(provider: MailboxProvider.yahoo);

  static const channel =
      MethodChannel('com.jamdesigns.scamshield/yahoo_mailbox');
  final MailboxTokenSource _tokenSource;
  String? _email;
  bool _closed = false;

  @override
  Future<String> profileEmail() async {
    if (_closed) throw const MailboxException('connection_closed');
    final email = await super.profileEmail();
    if (_closed) throw const MailboxException('connection_closed');
    return _email = email;
  }

  Future<T?> _call<T>(String method, Map<String, Object> arguments) async {
    if (_closed) throw const MailboxException('connection_closed');
    final email = _email;
    if (email == null) throw const MailboxException('authorization_required');
    try {
      final token = await _tokenSource();
      if (_closed) throw const MailboxException('connection_closed');
      if (token.isEmpty ||
          token.length > 16384 ||
          RegExp(r'[\x00-\x20\x7f]').hasMatch(token)) {
        throw const MailboxException('authorization_required');
      }
      final result = await channel.invokeMethod<T>(method, {
        ...arguments,
        'email': email,
        'accessToken': token
      }).timeout(const Duration(seconds: 45));
      if (_closed) {
        if (result is Uint8List) result.fillRange(0, result.length, 0);
        throw const MailboxException('connection_closed');
      }
      return result;
    } on PlatformException catch (error) {
      const safe = {
        'authorization_required',
        'original_too_large',
        'invalid_message',
        'invalid_cursor',
        'connection_closed',
        'mailbox_busy'
      };
      throw MailboxException(
          safe.contains(error.code) ? error.code : 'provider_unavailable');
    } on MailboxException {
      rethrow;
    } catch (_) {
      close();
      throw const MailboxException('provider_unavailable');
    }
  }

  @override
  Future<MailboxMessagePage> listMessages({String? cursor}) async {
    if (cursor != null && !RegExp(r'^\d{1,10}:\d{1,10}$').hasMatch(cursor)) {
      throw const MailboxException('invalid_cursor');
    }
    final result =
        await _call<Map>('list', {if (cursor != null) 'cursor': cursor});
    final rows = result?['messages'];
    final next = result?['nextCursor'];
    if (rows is! List ||
        rows.length > 10 ||
        (next != null &&
            (next is! String ||
                !RegExp(r'^\d{1,10}:\d{1,10}$').hasMatch(next)))) {
      throw const MailboxException('invalid_response');
    }
    final messages = rows.map((row) {
      if (row is! Map ||
          !['id', 'subject', 'from', 'date'].every(
              (k) => row[k] is String && (row[k] as String).length <= 4096) ||
          !RegExp(r'^\d{1,10}:\d{1,10}$').hasMatch(row['id'] as String)) {
        throw const MailboxException('invalid_response');
      }
      return MailboxMessage(
          id: row['id'] as String,
          subject: row['subject'] as String,
          from: row['from'] as String,
          date: row['date'] as String);
    }).toList(growable: false);
    return MailboxMessagePage(messages, next as String?);
  }

  @override
  Future<Uint8List> fetchOriginal(String messageId) async {
    if (!RegExp(r'^\d{1,10}:\d{1,10}$').hasMatch(messageId)) {
      throw const MailboxException('invalid_message');
    }
    final bytes = await _call<Uint8List>('original', {'id': messageId});
    if (bytes == null || bytes.isEmpty) {
      throw const MailboxException('invalid_original');
    }
    if (bytes.length > MailboxClient.maxOriginalBytes) {
      bytes.fillRange(0, bytes.length, 0);
      throw const MailboxException('original_too_large');
    }
    return bytes;
  }

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    _email = null;
    super.close();
    unawaited(channel.invokeMethod<void>('close').catchError((Object _) {}));
  }
}
