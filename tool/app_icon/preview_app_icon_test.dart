// Renders a comparison sheet of all icon designs to build/app_icon_preview.png:
// iOS (rounded square), Android adaptive (circle), small sizes and the themed monochrome icon.
// Run: flutter test tool/app_icon/preview_app_icon_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

import 'app_icon_painter.dart';

const out = 'build/app_icon_preview.png';

void main() {
  testWidgets('icon preview sheet', (tester) async {
    await tester.runAsync(() async {
      const big = 300.0, small = 64.0, gap = 40.0;
      final designs = IconDesign.values;
      const colW = big + gap;
      final width = designs.length * colW + gap;
      const height = gap + big + gap + big + gap + small + gap + 150 + gap;

      final rec = ui.PictureRecorder();
      final c = ui.Canvas(rec);
      c.drawRect(ui.Rect.fromLTWH(0, 0, width, height), ui.Paint()..color = const ui.Color(0xFFF2F2F2));

      void icon(IconDesign d, ui.Offset at, double s, {required bool circle}) {
        c.save();
        c.translate(at.dx, at.dy);
        final rect = ui.Rect.fromLTWH(0, 0, s, s);
        circle ? c.clipPath(ui.Path()..addOval(rect)) : c.clipRRect(ui.RRect.fromRectAndRadius(rect, ui.Radius.circular(s * 0.22)));
        if (circle) {
          // Android adaptive: background + foreground layers, cropped to the visible 2/3.
          c.translate(-s * 0.25, -s * 0.25);
          paintAppIcon(c, s * 1.5, IconVariant.background, design: d);
          paintAppIcon(c, s * 1.5, IconVariant.foreground, design: d);
        } else {
          paintAppIcon(c, s, IconVariant.full, design: d);
        }
        c.restore();
      }

      for (var i = 0; i < designs.length; i++) {
        final x = gap + i * colW;
        icon(designs[i], ui.Offset(x, gap), big, circle: false);
        icon(designs[i], ui.Offset(x, gap * 2 + big), big, circle: true);
        icon(designs[i], ui.Offset(x, gap * 3 + big * 2), small, circle: false);
        icon(designs[i], ui.Offset(x + small + 20, gap * 3 + big * 2 + 8), 48, circle: true);
        // Monochrome (themed) on a dark tile.
        final my = gap * 4 + big * 2 + small;
        c.save();
        c.translate(x, my);
        c.clipPath(ui.Path()..addOval(const ui.Rect.fromLTWH(0, 0, 150, 150)));
        c.drawRect(const ui.Rect.fromLTWH(0, 0, 150, 150), ui.Paint()..color = const ui.Color(0xFF3B3F45));
        c.translate(-150 * 0.25, -150 * 0.25);
        paintAppIcon(c, 225, IconVariant.monochrome, design: designs[i]);
        c.restore();
      }

      final image = await rec.endRecording().toImage(width.toInt(), height.toInt());
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File(out)..createSync(recursive: true)..writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  });
}
