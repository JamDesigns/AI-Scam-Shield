import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> loadLocalePreviewFonts() async {
  final path = Platform.environment['SHIELD_PREVIEW_FONTS'];
  if (path == null) return;
  for (final entry in {
    'Roboto': 'roboto-regular.ttf',
    'MaterialIcons': 'materialicons-regular.otf'
  }.entries) {
    final loader = FontLoader(entry.key)
      ..addFont(File('$path/${entry.value}')
          .readAsBytes()
          .then(ByteData.sublistView));
    await loader.load();
  }
}

Future<void> saveLocalePreview(
    WidgetTester tester, Finder finder, String name) async {
  final path = Platform.environment['SHIELD_ACCOUNT_PREVIEW_DIR'];
  if (path == null) return;
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(finder);
    final image = await boundary.toImage(pixelRatio: 1);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(path).create(recursive: true);
    await File('$path/$name.png').writeAsBytes(data!.buffer.asUint8List());
    image.dispose();
  });
}
