// Renders the app icon PNGs from app_icon_painter.dart.
//
// Run:  flutter test tool/app_icon/generate_app_icon_test.dart
// then: dart run flutter_launcher_icons
//
// Lives outside test/ on purpose: it writes files and must only run on demand.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'app_icon_painter.dart';

const _outDir = 'assets/app_icon';
const _storeDir = 'assets/app_icon/store';

Future<img.Image> _render(IconVariant variant, int size) async {
  final recorder = ui.PictureRecorder();
  paintAppIcon(ui.Canvas(recorder), size.toDouble(), variant);
  final image = await recorder.endRecording().toImage(size, size);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  return img.Image.fromBytes(
    width: size,
    height: size,
    bytes: bytes!.buffer,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  );
}

void _write(String path, img.Image image) {
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(img.encodePng(image));
}

/// Stores reject or mishandle transparency on the main icon: flatten to RGB.
img.Image _opaque(img.Image image) => image.convert(numChannels: 3);

void main() {
  testWidgets('generate app icon PNGs', (tester) async {
    await tester.runAsync(() async {
      // Sources for flutter_launcher_icons.
      _write('$_outDir/icon.png', _opaque(await _render(IconVariant.full, 1024)));
      _write('$_outDir/foreground.png', await _render(IconVariant.foreground, 1024));
      _write('$_outDir/background.png', _opaque(await _render(IconVariant.background, 1024)));
      _write('$_outDir/monochrome.png', await _render(IconVariant.monochrome, 1024));

      // Store listings.
      _write('$_storeDir/google_play_512.png', _opaque(await _render(IconVariant.full, 512)));
      _write('$_storeDir/app_store_1024.png', _opaque(await _render(IconVariant.full, 1024)));
    });
  });
}
