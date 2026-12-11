import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:scam_shield_mvp/core/api_client.dart';
import 'package:scam_shield_mvp/core/app_platform.dart';
import 'package:scam_shield_mvp/features/scan/analysis_request_keys.dart';
import 'package:scam_shield_mvp/features/scan/email_analysis.dart';
import 'package:scam_shield_mvp/features/scan/scan_models.dart';
import 'package:scam_shield_mvp/features/scan/scan_page.dart';
import 'package:scam_shield_mvp/features/scan/scan_action_advice.dart';
import 'package:scam_shield_mvp/features/scan/scan_service.dart';
import 'package:scam_shield_mvp/features/scan/shared_input.dart';
import 'package:scam_shield_mvp/i18n/app_localizations.dart';
import 'package:scam_shield_mvp/i18n/locale_delegates.dart';
import 'all_locales_widgets_test.dart' show pumpLocalizedApp;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temporary;
  setUp(() async {
    temporary = await Directory.systemTemp.createTemp('email-import-test-');
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(AppPlatform.channel, null);
    await temporary.delete(recursive: true);
  });

  test('native file metadata is retained and generic files are not emails', () {
    final input = SharedInput.fromMessage({
      'eventId': 'one',
      'path': '/cache/uuid.eml',
      'mimeType': 'message/rfc822',
      'fileName': 'original.eml',
      'size': 512
    })!;
    expect(input.kind, SharedInputKind.email);
    expect(input.fileName, 'original.eml');
    expect(input.size, 512);
    expect(
        SharedInput.fromMessage({
          'eventId': 'two',
          'path': '/cache/a.bin',
          'mimeType': 'application/octet-stream'
        })!
            .kind,
        SharedInputKind.text);
  });

  test('picker cancellation and cache cleanup use the existing native channel',
      () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(AppPlatform.channel, (call) async {
      calls.add(call);
      return null;
    });
    expect(await AppPlatform.pickEmail(), isNull);
    await AppPlatform.releaseSharedFile('/cache/shared-media-one.eml');
    expect(calls.map((e) => e.method), ['pickEmail', 'releaseSharedFile']);
    expect(calls.last.arguments, {'path': '/cache/shared-media-one.eml'});
  });

  test('evidence tolerates omitted and invalid optional fields', () {
    final absent = EmailAnalysisResult.fromJson({});
    expect(absent.assessment.isInconclusive, isTrue);
    expect(absent.strings('hiddenText'), isEmpty);
    final partial = EmailAnalysisResult.fromJson({
      'email': {
        'subject': 1,
        'links': [
          null,
          {'url': 'https://example.test'}
        ],
        'hiddenText': [false, 'hidden'],
        'attachments': null,
      }
    });
    expect(partial.text('subject'), '');
    expect(partial.objects('links'), hasLength(1));
    expect(partial.strings('hiddenText'), ['hidden']);
    expect(
        ScanActivityItem.fromJson({'inputType': 'email'})
            .localizedMediaLabelKey,
        'email.title');
  });

  test(
      'retry after uncertain email response reuses its key across copied paths and restart',
      () async {
    final first = File('${temporary.path}/first.eml');
    final copy = File('${temporary.path}/copy.eml');
    const email = 'From: sender@example.test\r\nSubject: test\r\n\r\nhello';
    await first.writeAsString(email);
    await copy.writeAsString(email);
    final a = await AnalysisRequestKeys.fileSignature(
        path: first.path, modality: 'email', contextText: '', language: 'es');
    final b = await AnalysisRequestKeys.fileSignature(
        path: copy.path, modality: 'email', contextText: '', language: 'es');
    final initial = await AnalysisRequestKeys().forSignature(a);
    expect(await AnalysisRequestKeys().forSignature(b), initial);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('pending_analysis_request_keys'),
        isNot(contains(email)));
    final completed = AnalysisRequestKeys();
    await completed.complete(a);
    expect(await completed.forSignature(a), isNot(initial));
  });

  test(
      'multipart email uses authentication, output language, filename and idempotency',
      () async {
    final file = File('${temporary.path}/original.eml');
    await file.writeAsString('From: sender@example.test\r\n\r\nmessage');
    var requests = 0;
    final api = ApiClient(
        deviceId: 'device',
        accessToken: 'test-token',
        localeLanguageCode: 'es',
        baseUrl: 'https://api.example.test',
        client: MockClient((request) async {
          requests++;
          expect(request.url.path, '/email-analysis');
          expect(request.headers['authorization'], 'Bearer test-token');
          expect(request.headers['Idempotency-Key'], 'same-key');
          expect(
              request.body, contains('name="email"; filename="original.eml"'));
          expect(request.body, contains('message/rfc822'));
          expect(request.body, contains('name="outputLanguage"\r\n\r\nes'));
          return http.Response(
              jsonEncode({
                'riskScore': 75,
                'category': 'high_risk',
                'email': {
                  'status': 'partial_scan',
                  'attachments': [
                    {'filename': 'file.pdf', 'status': 'not_analyzed'}
                  ]
                }
              }),
              200);
        }));
    final service = ScanService(api);
    final result = await service.analyzeEmail(
        filePath: file.path, idempotencyKey: 'same-key');
    expect(result.assessment.riskScore, 75);
    expect(result.objects('attachments').single['status'], 'not_analyzed');
    expect(requests, 1);
    api.close();
  });

  for (final confirm in [false, true]) {
    testWidgets(
        'email preview requires explicit ${confirm ? 'confirmation' : 'cancellation'}',
        (tester) async {
      bool? decision;
      const locale = Locale('en', 'GB');
      await pumpLocalizedApp(
          tester,
          locale,
          MaterialApp(
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: appLocalizationDelegates,
            home: Builder(
                builder: (context) => Scaffold(
                    body: TextButton(
                        onPressed: () async {
                          decision = await showDialog<bool>(
                              context: context,
                              builder: (_) => const EmailUploadDialog(
                                  fileName: 'original.eml', size: 2048));
                        },
                        child: const Text('Open preview')))),
          ));
      await tester.tap(find.text('Open preview'));
      await tester.pumpAndSettle();
      expect(decision, isNull);
      expect(find.textContaining('original.eml'), findsOneWidget);
      expect(find.textContaining('2.0 KB'), findsOneWidget);
      await tester
          .tap(find.byKey(Key(confirm ? 'email-confirm' : 'email-cancel')));
      await tester.pumpAndSettle();
      expect(decision, confirm);
      expect(find.byType(EmailUploadDialog), findsNothing);
    });
  }

  testWidgets(
      'partial evidence shows attachments unanalysed and URLs as inert text',
      (tester) async {
    final result = EmailAnalysisResult.fromJson({
      'email': {
        'links': [
          {
            'label': 'Bank login',
            'url': 'https://example.test',
            'mismatch': true
          }
        ],
        'hiddenText': ['<span>hidden</span>'],
        'attachments': [
          {'filename': 'invoice.pdf'}
        ],
        'limitations': ['links_not_visited', 'unexpected_code'],
      }
    });
    const locale = Locale('en', 'GB');
    await pumpLocalizedApp(
        tester,
        locale,
        MaterialApp(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: appLocalizationDelegates,
          home: Scaffold(
              body: SingleChildScrollView(
                  child: EmailEvidenceCard(result: result))),
        ));
    expect(find.textContaining('invoice.pdf'), findsOneWidget);
    expect(find.textContaining('Not analyzed'), findsOneWidget);
    expect(find.text('<span>hidden</span>'), findsOneWidget);
    expect(find.text('unexpected_code'), findsNothing);
    expect(find.byType(InkWell), findsNothing);
  });
  test('copied or shared email advice always retains the scope warning', () {
    final advice = buildScanActionAdviceContent(
      result: ScanResult.fromJson({'riskScore': 20, 'category': 'low_risk'}),
      translate: (key) => key,
      formatReason: (value) => value,
      scopeNotice: 'Partial email analysis: attachments not analyzed',
    );
    expect(advice.safetyAdvice,
        contains('Partial email analysis: attachments not analyzed'));
  });

  for (final scenario in [
    'cold-cancel',
    'picker-success',
    'warm-error',
    'warm-queue'
  ]) {
    testWidgets(
        'ScanPage $scenario confirms before POST and always releases cached email',
        (tester) async {
      final file = File('${temporary.path}/shared-media-test.eml');
      await tester.runAsync(() => file.writeAsString(
          'From: sender@example.test\r\nSubject: sample\r\n\r\nhello'));
      final message = {
        'eventId': scenario,
        'path': file.path,
        'fileName': 'sample.eml',
        'mimeType': 'message/rfc822',
        'size': 60
      };
      final second = File('${temporary.path}/shared-media-second.eml');
      await tester.runAsync(() => file.copy(second.path));
      final released = <String>[];
      var uploads = 0;
      const secure =
          MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
      const textRecognizer = MethodChannel('google_mlkit_text_recognizer');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
          secure,
          (call) async => call.method == 'read'
              ? jsonEncode({
                  'deviceId': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
                  'accessToken': 'test-token-of-at-least-thirty-two-characters',
                  'timeZone': 'UTC'
                })
              : null);
      messenger.setMockMethodCallHandler(textRecognizer, (_) async => null);
      messenger.setMockMethodCallHandler(AppPlatform.channel, (call) async {
        if (call.method == 'getInitialSharedContent') {
          return scenario == 'cold-cancel' ? message : null;
        }
        if (call.method == 'pickEmail') return message;
        if (call.method == 'releaseSharedFile') {
          released.add((call.arguments as Map)['path'] as String);
        }
        return null;
      });
      final client = MockClient((request) async {
        if (request.url.path == '/email-analysis') {
          uploads++;
          return scenario == 'warm-error'
              ? http.Response('{"error":"email_invalid"}', 422)
              : http.Response(
                  '{"riskScore":30,"category":"low_risk","email":{"status":"partial_scan"}}',
                  200);
        }
        if (request.url.path == '/usage/week') {
          return http.Response(
              '{"isPremium":false,"weeklyRemaining":10,"aiWeeklyRemaining":1,"totalWeeklyRemaining":11,"nextAnalysisUsesAi":true}',
              200);
        }
        return http.Response('{"isPremium":false,"linked":false}', 200);
      });
      await http.runWithClient(() async {
        const locale = Locale('en', 'GB');
        await pumpLocalizedApp(
            tester,
            locale,
            const MaterialApp(
              locale: locale,
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: appLocalizationDelegates,
              home: ScanPage(),
            ));
        if (scenario == 'picker-success') {
          await tester.tap(find.byKey(const ValueKey('scan-mode-email')));
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(
              find.byKey(const Key('email-pick')), 180,
              scrollable: find.byType(Scrollable).first);
          await tester.ensureVisible(find.byKey(const Key('email-pick')));
          await tester.pump(const Duration(milliseconds: 300));
          for (var i = 0;
              i < 30 &&
                  tester
                          .widget<OutlinedButton>(
                              find.byKey(const Key('email-pick')))
                          .onPressed ==
                      null;
              i++) {
            await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 10)));
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(
              tester
                  .widget<OutlinedButton>(find.byKey(const Key('email-pick')))
                  .onPressed,
              isNotNull);
          await tester.tap(find.byKey(const Key('email-pick')));
        } else if (scenario.startsWith('warm')) {
          tester.binding.channelBuffers.push(
              AppPlatform.channel.name,
              const StandardMethodCodec()
                  .encodeMethodCall(MethodCall('onSharedContent', message)),
              (_) {});
        }
        for (var i = 0;
            i < 10 && find.byType(EmailUploadDialog).evaluate().isEmpty;
            i++) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)));
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.byType(EmailUploadDialog), findsOneWidget);
        expect(uploads, 0);
        // Shared emails select their mode, and consent remains a busy operation.
        expect(find.byType(TextField), findsNothing);
        for (final mode in ['text', 'image', 'video', 'email']) {
          expect(
              tester
                  .widget<OutlinedButton>(
                      find.byKey(ValueKey('scan-mode-$mode')))
                  .onPressed,
              isNull);
        }
        if (scenario == 'warm-queue') {
          tester.binding.channelBuffers.push(
              AppPlatform.channel.name,
              const StandardMethodCodec()
                  .encodeMethodCall(MethodCall('onSharedContent', {
                ...message,
                'eventId': 'second-queued',
                'path': second.path,
                'fileName': 'queued.eml',
              })),
              (_) {});
          await tester.pump(const Duration(milliseconds: 100));
          expect(find.byType(EmailUploadDialog), findsOneWidget);
          expect(uploads, 0);
          await tester.tap(find.byKey(const Key('email-cancel')));
          for (var i = 0;
              i < 20 && find.textContaining('queued.eml').evaluate().isEmpty;
              i++) {
            await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 10)));
            await tester.pump(const Duration(milliseconds: 100));
          }
          await tester.pump(const Duration(milliseconds: 300));
          expect(released, [file.path]);
          expect(find.textContaining('queued.eml'), findsOneWidget);
          expect(find.byType(EmailUploadDialog), findsOneWidget);
          expect(uploads, 0);
        }
        await tester.tap(find.byKey(
            Key(scenario == 'cold-cancel' ? 'email-cancel' : 'email-confirm')));
        for (var i = 0;
            i < 10 && released.length < (scenario == 'warm-queue' ? 2 : 1);
            i++) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)));
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(uploads, scenario == 'cold-cancel' ? 0 : 1);
        expect(
            released, [file.path, if (scenario == 'warm-queue') second.path]);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 100));
      }, () => client);
      messenger.setMockMethodCallHandler(secure, null);
      messenger.setMockMethodCallHandler(textRecognizer, null);
    });
  }
}
