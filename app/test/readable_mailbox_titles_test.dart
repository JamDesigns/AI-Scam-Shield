import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scam_shield_mvp/features/mailbox/mailbox_page.dart';
import 'package:scam_shield_mvp/features/mailbox/mailbox_permissions_page.dart';
import 'package:scam_shield_mvp/i18n/app_localizations.dart';
import 'locale_preview.dart';
import 'luminous_design_test.dart' as design;

void main() {
  setUpAll(loadLocalePreviewFonts);
  for (final locale in AppLocalizations.supportedLocales) {
    for (final permissions in [false, true]) {
      testWidgets(
          '${locale.toLanguageTag()} complete mailbox title permissions=$permissions',
          (tester) async {
        tester.view.physicalSize = const Size(320, 760);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await design.show(tester, locale,
            permissions ? const MailboxPermissionsPage() : const MailboxPage(),
            scale: 1.8);
        final title = find.descendant(
            of: find.byType(AppBar), matching: find.byType(Text));
        expect(title, findsOneWidget);
        final paragraph = tester.renderObject<RenderParagraph>(title);
        expect(paragraph.didExceedMaxLines, isFalse);
        final box = tester.getRect(title);
        final bar = tester.getRect(find.byType(AppBar));
        expect(box.top, greaterThanOrEqualTo(bar.top));
        expect(box.bottom, lessThanOrEqualTo(bar.bottom));
        expect(box.right, lessThanOrEqualTo(320));
        expect(tester.takeException(), isNull);
      });
    }
  }
}
