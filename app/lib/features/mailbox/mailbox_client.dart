import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

enum MailboxProvider { gmail, microsoft, yahoo }

/// Transport errors intentionally contain neither provider responses nor PII.
class MailboxException implements Exception {
  const MailboxException(this.code);
  final String code;
  @override
  String toString() => code;
}

class MailboxMessage {
  const MailboxMessage(
      {required this.id,
      required this.subject,
      required this.from,
      required this.date});
  final String id;
  final String subject;
  final String from;
  final String date;
}

class MailboxMessagePage {
  const MailboxMessagePage(this.messages, this.nextCursor);
  final List<MailboxMessage> messages;
  final String? nextCursor;
}

class SelectedMailboxEmail {
  const SelectedMailboxEmail({required this.bytes, required this.provider});
  final Uint8List bytes;
  final MailboxProvider provider;
}

typedef MailboxTokenSource = Future<String> Function();

/// Read-only provider transport. Tokens remain on the device; this class never
/// contacts the product API or renders/follows anything found inside a message.
class MailboxClient {
  MailboxClient(
      {required this.provider,
      required MailboxTokenSource tokenSource,
      http.Client? client,
      this.timeout = const Duration(seconds: 40)})
      : _tokenSource = tokenSource,
        _client = client ?? http.Client(),
        _ownsClient = client == null;

  static const maxOriginalBytes = 5 * 1024 * 1024;
  static const _maxJsonBytes = 8 * 1024 * 1024;
  static const _graphSelect = 'id,subject,from,receivedDateTime';
  final MailboxProvider provider;
  final MailboxTokenSource _tokenSource;
  final http.Client _client;
  final bool _ownsClient;
  final Duration timeout;
  bool _closed = false;
  final _abortBodies = <void Function()>{};

  Future<String> profileEmail() async {
    _checkOpen();
    if (provider == MailboxProvider.microsoft) {
      throw const MailboxException('profile_unavailable');
    }
    final profile = await _json(provider == MailboxProvider.yahoo
        ? Uri.https('api.login.yahoo.com', '/openid/v1/userinfo')
        : Uri.https('gmail.googleapis.com', '/gmail/v1/users/me/profile'));
    final email =
        profile[provider == MailboxProvider.yahoo ? 'email' : 'emailAddress'];
    if (email is! String ||
        email.length > 320 ||
        !RegExp(r'^[^\s\x00-\x1f\x7f@]+@[^\s\x00-\x1f\x7f@]+$')
            .hasMatch(email)) {
      throw const MailboxException('invalid_response');
    }
    return email;
  }

  Future<MailboxMessagePage> listMessages({String? cursor}) async {
    _checkOpen();
    if (provider == MailboxProvider.yahoo) {
      throw const MailboxException('mailbox_not_configured');
    }
    if (provider == MailboxProvider.gmail) {
      if (cursor != null &&
          !RegExp(r'^[A-Za-z0-9_=-]{1,4096}$').hasMatch(cursor)) {
        throw const MailboxException('invalid_cursor');
      }
      final page = await _json(
          Uri.https('gmail.googleapis.com', '/gmail/v1/users/me/messages', {
        'maxResults': '10',
        'includeSpamTrash': 'true',
        if (cursor != null) 'pageToken': cursor
      }));
      final entries = _entries(page['messages']);
      final messages = <MailboxMessage>[];
      // Bounded and sequential: no unbounded mailbox fan-out.
      for (final entry in entries) {
        final id = _id(entry['id']);
        final data = await _json(Uri.https(
            'gmail.googleapis.com', '/gmail/v1/users/me/messages/$id', {
          'format': 'metadata',
          'metadataHeaders': ['Subject', 'From', 'Date']
        }));
        final payload = data['payload'];
        final headers = payload is Map ? payload['headers'] : null;
        String header(String name) {
          if (headers is! List) return '';
          for (final value in headers) {
            if (value is Map &&
                value['name'] is String &&
                (value['name'] as String).toLowerCase() == name) {
              return _text(value['value']);
            }
          }
          return '';
        }

        messages.add(MailboxMessage(
            id: id,
            subject: header('subject'),
            from: header('from'),
            date: header('date')));
      }
      final next = _nextToken(page['nextPageToken']);
      return MailboxMessagePage(List.unmodifiable(messages), next);
    }
    final uri = cursor == null
        ? Uri.https('graph.microsoft.com', '/v1.0/me/messages',
            {r'$top': '10', r'$select': _graphSelect})
        : _graphCursor(cursor);
    final page = await _json(uri);
    final messages = _entries(page['value']).map((entry) {
      final from = entry['from'];
      final address = from is Map ? from['emailAddress'] : null;
      return MailboxMessage(
          id: _id(entry['id']),
          subject: _text(entry['subject']),
          from: address is Map ? _text(address['address']) : '',
          date: _text(entry['receivedDateTime']));
    }).toList(growable: false);
    final next = page['@odata.nextLink'];
    if (next != null && next is! String) {
      throw const MailboxException('invalid_response');
    }
    if (next is String) _graphCursor(next);
    return MailboxMessagePage(messages, next as String?);
  }

  Future<Uint8List> fetchOriginal(String messageId) async {
    _checkOpen();
    if (provider == MailboxProvider.yahoo) {
      throw const MailboxException('mailbox_not_configured');
    }
    final id = _id(messageId);
    if (provider == MailboxProvider.gmail) {
      final data = await _json(Uri.https('gmail.googleapis.com',
          '/gmail/v1/users/me/messages/$id', {'format': 'raw'}));
      final raw = data['raw'];
      if (raw is! String || raw.isEmpty) {
        throw const MailboxException('invalid_original');
      }
      if (raw.length > ((maxOriginalBytes + 2) ~/ 3) * 4) {
        throw const MailboxException('original_too_large');
      }
      // Some Dart runtimes recurse for a repeated regular-expression group.
      // Validate large originals in a bounded linear pass, without regex stacks.
      var padding = 0;
      for (final char in raw.codeUnits) {
        if (char == 61) {
          if (++padding > 2) {
            throw const MailboxException('invalid_original');
          }
        } else if (padding != 0 ||
            !((char >= 65 && char <= 90) ||
                (char >= 97 && char <= 122) ||
                (char >= 48 && char <= 57) ||
                char == 45 ||
                char == 95)) {
          throw const MailboxException('invalid_original');
        }
      }
      try {
        final bytes = base64Url.decode(base64Url.normalize(raw));
        return _original(bytes);
      } on FormatException {
        throw const MailboxException('invalid_original');
      }
    }
    final uri = Uri(
        scheme: 'https',
        host: 'graph.microsoft.com',
        pathSegments: ['v1.0', 'me', 'messages', id, r'$value']);
    return _original(
        await _get(uri, maxOriginalBytes, accept: 'message/rfc822'));
  }

  Uint8List _original(Uint8List bytes) {
    if (bytes.isEmpty) throw const MailboxException('invalid_original');
    if (bytes.length > maxOriginalBytes) {
      throw const MailboxException('original_too_large');
    }
    return bytes;
  }

  List<Map<String, dynamic>> _entries(Object? value) {
    if (value == null) return const [];
    if (value is! List ||
        value.length > 10 ||
        value.any((entry) => entry is! Map<String, dynamic>)) {
      throw const MailboxException('invalid_response');
    }
    return value.cast<Map<String, dynamic>>();
  }

  String _id(Object? value) {
    final valid = provider == MailboxProvider.gmail
        ? RegExp(r'^[A-Za-z0-9_-]{1,128}$')
        : RegExp(r'^[A-Za-z0-9_+/=-]{1,2048}$');
    if (value is! String || !valid.hasMatch(value)) {
      throw const MailboxException('invalid_message');
    }
    return value;
  }

  String? _nextToken(Object? value) {
    if (value == null) return null;
    if (value is! String ||
        !RegExp(r'^[A-Za-z0-9_=-]{1,4096}$').hasMatch(value)) {
      throw const MailboxException('invalid_cursor');
    }
    return value;
  }

  Uri _graphCursor(String cursor) {
    final uri = Uri.tryParse(cursor);
    const allowed = {r'$top', r'$select', r'$skip', r'$skiptoken'};
    if (cursor.length > 8192 ||
        !RegExp(r'^https://graph\.microsoft\.com/', caseSensitive: false)
            .hasMatch(cursor) ||
        RegExp(r'[\x00-\x20\x7f]').hasMatch(cursor) ||
        uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'graph.microsoft.com' ||
        uri.hasPort ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment ||
        uri.path != '/v1.0/me/messages' ||
        uri.queryParametersAll.entries
            .any((e) => !allowed.contains(e.key) || e.value.length != 1) ||
        (uri.queryParameters[r'$select'] != null &&
            uri.queryParameters[r'$select'] != _graphSelect) ||
        (uri.queryParameters[r'$top'] != null &&
            uri.queryParameters[r'$top'] != '10')) {
      throw const MailboxException('invalid_cursor');
    }
    return uri;
  }

  String _text(Object? value) {
    if (value is! String) return '';
    final clean = value.replaceAll(RegExp(r'[\x00-\x1f\x7f]'), ' ').trim();
    return clean.substring(0, clean.length.clamp(0, 1000));
  }

  Future<Map<String, dynamic>> _json(Uri uri) async {
    try {
      final data = jsonDecode(utf8.decode(await _get(uri, _maxJsonBytes)));
      if (data is! Map<String, dynamic>) {
        throw const MailboxException('invalid_response');
      }
      return data;
    } on FormatException {
      throw const MailboxException('invalid_response');
    }
  }

  Future<Uint8List> _get(Uri uri, int limit,
      {String accept = 'application/json'}) async {
    _checkOpen();
    final watch = Stopwatch()..start();
    try {
      final token = await _tokenSource().timeout(timeout);
      _checkOpen();
      if (token.isEmpty ||
          token.length > 16384 ||
          RegExp(r'[\x00-\x20\x7f]').hasMatch(token)) {
        throw const MailboxException('authorization_required');
      }
      final remaining = timeout - watch.elapsed;
      if (remaining <= Duration.zero) throw TimeoutException('deadline');
      final request = http.Request('GET', uri)
        ..followRedirects = false
        ..headers.addAll({'authorization': 'Bearer $token', 'accept': accept});
      final response = await _client.send(request).timeout(remaining);
      if (_closed) {
        await response.stream.listen((_) {}).cancel();
        _checkOpen();
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        await response.stream.listen((_) {}).cancel();
        throw MailboxException(switch (response.statusCode) {
          401 => 'authorization_required',
          403 => 'access_denied',
          404 => 'message_unavailable',
          429 => 'rate_limited',
          _ => 'provider_unavailable',
        });
      }
      if ((response.contentLength ?? 0) > limit) {
        await response.stream.listen((_) {}).cancel();
        throw const MailboxException('original_too_large');
      }
      return await _boundedBody(
          response.stream, limit, timeout - watch.elapsed);
    } on MailboxException {
      rethrow;
    } on TimeoutException {
      throw const MailboxException('timeout');
    } catch (_) {
      _checkOpen();
      throw const MailboxException('provider_unavailable');
    }
  }

  Future<Uint8List> _boundedBody(
      Stream<List<int>> stream, int limit, Duration remaining) {
    final result = Completer<Uint8List>();
    final bytes = BytesBuilder(copy: false);
    StreamSubscription<List<int>>? subscription;
    Timer? timer;
    late void Function() abort;
    void fail(MailboxException error) {
      if (result.isCompleted) return;
      timer?.cancel();
      unawaited(subscription?.cancel());
      _abortBodies.remove(abort);
      result.completeError(error);
    }

    abort = () => fail(const MailboxException('connection_closed'));
    _abortBodies.add(abort);

    timer = Timer(remaining > Duration.zero ? remaining : Duration.zero,
        () => fail(const MailboxException('timeout')));
    subscription = stream.listen((chunk) {
      if (_closed) return fail(const MailboxException('connection_closed'));
      if (bytes.length + chunk.length > limit) {
        return fail(const MailboxException('original_too_large'));
      }
      bytes.add(chunk);
    }, onError: (Object _) {
      fail(const MailboxException('provider_unavailable'));
    }, onDone: () {
      if (result.isCompleted) return;
      if (_closed) return abort();
      timer?.cancel();
      _abortBodies.remove(abort);
      result.complete(bytes.takeBytes());
    }, cancelOnError: true);
    return result.future;
  }

  void _checkOpen() {
    if (_closed) throw const MailboxException('connection_closed');
  }

  void close() {
    _closed = true;
    for (final abort in _abortBodies.toList()) {
      abort();
    }
    if (_ownsClient) _client.close();
  }
}
