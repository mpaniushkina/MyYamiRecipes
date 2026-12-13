import 'dart:math' as math;
import 'dart:ui';

/// App icon artwork drawn in code. All coordinates are in unit space (0..1)
/// and scaled to the requested size, so every PNG variant comes from one source.
enum IconVariant {
  /// Background + motif, full bleed (iOS, stores, legacy Android icons).
  full,

  /// Motif only, transparent, shrunk into the Android adaptive-icon safe zone.
  foreground,

  /// Gradient only (Android adaptive-icon background layer).
  background,

  /// White motif silhouette with details cut out (Android 13 themed icon).
  monochrome,
}

/// Available artworks; [appIconDesign] is the one shipped.
enum IconDesign { bowl, book, bookPlate, sheet, plate }

const IconDesign appIconDesign = IconDesign.bookPlate;

const _gradientStart = Color(0xFFFF8A50);
const _gradientEnd = Color(0xFFE64A19);

/// Adaptive icons show only the central ~2/3 of the layer, so the motif is
/// scaled down to look the same size as on the full icon.
const _adaptiveScale = 0.66;

void paintAppIcon(
  Canvas canvas,
  double size,
  IconVariant variant, {
  IconDesign design = appIconDesign,
}) {
  canvas.save();
  canvas.scale(size);

  if (variant == IconVariant.full || variant == IconVariant.background) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 1, 1),
      Paint()
        ..shader = Gradient.linear(
          Offset.zero,
          const Offset(1, 1),
          const [_gradientStart, _gradientEnd],
        ),
    );
  }
  if (variant == IconVariant.background) {
    canvas.restore();
    return;
  }

  if (variant != IconVariant.full) {
    canvas.translate(0.5, 0.5);
    canvas.scale(_adaptiveScale);
    canvas.translate(-0.5, -0.5);
  }

  // saveLayer so monochrome details can be punched out with BlendMode.clear.
  canvas.saveLayer(const Rect.fromLTWH(0, 0, 1, 1), Paint());
  final ink = _Ink(mono: variant == IconVariant.monochrome);
  switch (design) {
    case IconDesign.bowl:
      _paintBowl(canvas, ink);
    case IconDesign.book:
      _paintBook(canvas, ink, plateOnCover: false);
    case IconDesign.bookPlate:
      _paintBook(canvas, ink, plateOnCover: true);
    case IconDesign.sheet:
      _paintSheet(canvas, ink);
    case IconDesign.plate:
      _paintPlate(canvas, ink);
  }
  canvas.restore();
  canvas.restore();
}

/// Paint factory that turns the colored artwork into a silhouette for the
/// monochrome layer: [base] shapes become white, [detail] shapes are cut out.
class _Ink {
  final bool mono;

  const _Ink({required this.mono});

  Paint base(Color color) => Paint()..color = mono ? const Color(0xFFFFFFFF) : color;

  Paint detail(Color color) => Paint()
    ..color = color
    ..blendMode = mono ? BlendMode.clear : BlendMode.srcOver;

  Paint baseStroke(Color color, double width) => base(color)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;

  Paint detailStroke(Color color, double width) => detail(color)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;
}

const _white = Color(0xFFFFFFFF);
const _cream = Color(0xFFFFF4EC);
const _peach = Color(0xFFFFD9C4);
const _orange = Color(0xFFFF7043);
const _deepOrange = Color(0xFFE64A19);
const _red = Color(0xFFE53935);
const _green = Color(0xFF43A047);
const _lightGreen = Color(0xFF7CC576);
const _yellow = Color(0xFFFFC928);
const _wood = Color(0xFFC77B43);

// ---------------------------------------------------------------- bowl

void _paintBowl(Canvas canvas, _Ink ink) {
  final fill = ink.base(_white);
  const rimY = 0.535;
  canvas.drawPath(
    Path()
      ..moveTo(0.215, rimY)
      ..arcTo(const Rect.fromLTRB(0.215, rimY - 0.25, 0.785, rimY + 0.25), 0, math.pi, false)
      ..close(),
    fill,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(const Rect.fromLTRB(0.18, rimY - 0.045, 0.82, rimY + 0.01), const Radius.circular(0.03)),
    fill,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(const Rect.fromLTRB(0.40, 0.765, 0.60, 0.815), const Radius.circular(0.02)),
    fill,
  );
  final steam = ink.baseStroke(_white, 0.042);
  _steam(canvas, steam, x: 0.37, bottom: 0.445, top: 0.28);
  _steam(canvas, steam, x: 0.50, bottom: 0.445, top: 0.19);
  _steam(canvas, steam, x: 0.63, bottom: 0.445, top: 0.28);
  _heart(canvas, ink.detail(_deepOrange), cx: 0.5, cy: 0.645, w: 0.17, h: 0.15);
}

void _steam(Canvas canvas, Paint paint, {required double x, required double bottom, required double top}) {
  final mid = (bottom + top) / 2;
  const sway = 0.04;
  canvas.drawPath(
    Path()
      ..moveTo(x, bottom)
      ..cubicTo(x - sway, bottom - (bottom - mid) * 0.35, x - sway, mid + (bottom - mid) * 0.35, x, mid)
      ..cubicTo(x + sway, mid - (mid - top) * 0.35, x + sway, top + (mid - top) * 0.35, x, top),
    paint,
  );
}

void _heart(Canvas canvas, Paint paint, {required double cx, required double cy, required double w, required double h}) {
  canvas.drawPath(
    Path()
      ..moveTo(cx, cy + h * 0.5)
      ..cubicTo(cx - w * 0.15, cy + h * 0.35, cx - w * 0.5, cy + h * 0.1, cx - w * 0.5, cy - h * 0.18)
      ..cubicTo(cx - w * 0.5, cy - h * 0.45, cx - w * 0.2, cy - h * 0.58, cx, cy - h * 0.28)
      ..cubicTo(cx + w * 0.2, cy - h * 0.58, cx + w * 0.5, cy - h * 0.45, cx + w * 0.5, cy - h * 0.18)
      ..cubicTo(cx + w * 0.5, cy + h * 0.1, cx + w * 0.15, cy + h * 0.35, cx, cy + h * 0.5)
      ..close(),
    paint,
  );
}

// ---------------------------------------------------------------- book

/// Closed recipe book: pages peeking out, spine, red bookmark ribbon and a
/// round label with a fork and spoon (or a plate of salad) on the cover.
void _paintBook(Canvas canvas, _Ink ink, {required bool plateOnCover}) {
  // Page block behind the cover (gives depth).
  canvas.drawRRect(
    RRect.fromRectAndRadius(const Rect.fromLTRB(0.27, 0.21, 0.80, 0.84), const Radius.circular(0.05)),
    ink.base(_white),
  );
  for (var i = 0; i < 3; i++) {
    final y = 0.805 + i * 0.012;
    canvas.drawLine(Offset(0.31, y), Offset(0.76, y), ink.detailStroke(_peach, 0.004));
  }

  // Bookmark ribbon, starting under the cover and hanging below it.
  canvas.drawPath(
    Path()
      ..moveTo(0.61, 0.70)
      ..lineTo(0.69, 0.70)
      ..lineTo(0.69, 0.91)
      ..lineTo(0.65, 0.875)
      ..lineTo(0.61, 0.91)
      ..close(),
    ink.detail(_red),
  );

  // Cover.
  final cover = RRect.fromRectAndRadius(const Rect.fromLTRB(0.22, 0.16, 0.76, 0.80), const Radius.circular(0.05));
  canvas.drawRRect(cover, ink.base(_cream));
  // Spine band.
  canvas.save();
  canvas.clipRRect(cover);
  canvas.drawRect(const Rect.fromLTRB(0.22, 0.16, 0.31, 0.80), ink.base(_peach));
  canvas.restore();
  canvas.drawLine(const Offset(0.31, 0.16), const Offset(0.31, 0.80), ink.detailStroke(_orange, 0.008));

  const c = Offset(0.535, 0.43);
  if (plateOnCover) {
    // Plate of salad on an orange ring (the ring keeps the white plate
    // visible on the cream cover).
    const radius = 0.168;
    canvas.drawCircle(c, radius + 0.02, ink.detail(_orange));
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(radius / 0.25);
    canvas.translate(-0.5, -0.5);
    _saladPlate(canvas, ink);
    canvas.restore();
  } else {
    // Round label with fork and spoon.
    canvas.drawCircle(c, 0.13, ink.detail(_orange));
    _fork(canvas, ink.base(_white), x: 0.495, top: 0.345, bottom: 0.52);
    _spoon(canvas, ink.base(_white), x: 0.575, top: 0.345, bottom: 0.52);
  }

  // Title lines (lower when the bigger plate is on the cover).
  final titleY = plateOnCover ? 0.685 : 0.645;
  canvas.drawLine(Offset(0.41, titleY), Offset(0.66, titleY), ink.detailStroke(_orange, 0.022));
  canvas.drawLine(Offset(0.45, titleY + 0.05), Offset(0.62, titleY + 0.05), ink.detailStroke(_peach, 0.018));
}

void _fork(Canvas canvas, Paint paint, {required double x, required double top, required double bottom}) {
  const w = 0.05;
  final tinesBottom = top + (bottom - top) * 0.38;
  // Tines.
  for (final dx in [-w / 2, 0.0, w / 2]) {
    canvas.drawLine(
      Offset(x + dx, top),
      Offset(x + dx, tinesBottom),
      Paint.from(paint)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.014
        ..strokeCap = StrokeCap.round,
    );
  }
  // Head joining the tines.
  canvas.drawRRect(
    RRect.fromRectAndRadius(Rect.fromLTRB(x - w / 2 - 0.0055, tinesBottom - 0.01, x + w / 2 + 0.0055, tinesBottom + 0.03),
        const Radius.circular(0.02)),
    paint,
  );
  // Handle.
  canvas.drawLine(
    Offset(x, tinesBottom + 0.02),
    Offset(x, bottom),
    Paint.from(paint)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.02
      ..strokeCap = StrokeCap.round,
  );
}

void _spoon(Canvas canvas, Paint paint, {required double x, required double top, required double bottom}) {
  final headBottom = top + (bottom - top) * 0.42;
  canvas.drawOval(Rect.fromLTRB(x - 0.03, top, x + 0.03, headBottom), paint);
  canvas.drawLine(
    Offset(x, headBottom - 0.01),
    Offset(x, bottom),
    Paint.from(paint)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.02
      ..strokeCap = StrokeCap.round,
  );
}

// ---------------------------------------------------------------- sheet

/// Recipe card: a sheet with a folded corner, a small dish picture, a title
/// and ingredient lines with bullets, plus a wooden spoon over the corner.
void _paintSheet(Canvas canvas, _Ink ink) {
  const l = 0.24, t = 0.15, r = 0.72, b = 0.84, fold = 0.11, rad = 0.04;
  final sheet = Path()
    ..moveTo(l + rad, t)
    ..lineTo(r - fold, t)
    ..lineTo(r, t + fold)
    ..lineTo(r, b - rad)
    ..arcToPoint(const Offset(r - rad, b), radius: const Radius.circular(rad))
    ..lineTo(l + rad, b)
    ..arcToPoint(const Offset(l, b - rad), radius: const Radius.circular(rad))
    ..lineTo(l, t + rad)
    ..arcToPoint(const Offset(l + rad, t), radius: const Radius.circular(rad))
    ..close();
  canvas.drawPath(sheet, ink.base(_white));
  // Folded corner.
  canvas.drawPath(
    Path()
      ..moveTo(r - fold, t)
      ..lineTo(r - fold, t + fold - 0.02)
      ..quadraticBezierTo(r - fold, t + fold, r - fold + 0.02, t + fold)
      ..lineTo(r, t + fold)
      ..close(),
    ink.detail(_peach),
  );

  // Dish picture: a small bowl with a heart, top left.
  canvas.drawCircle(const Offset(0.355, 0.30), 0.075, ink.detail(_orange));
  _heart(canvas, ink.base(_white), cx: 0.355, cy: 0.305, w: 0.075, h: 0.065);

  // Title next to the picture.
  canvas.drawLine(const Offset(0.47, 0.27), const Offset(0.585, 0.27), ink.detailStroke(_deepOrange, 0.024));
  canvas.drawLine(const Offset(0.47, 0.325), const Offset(0.55, 0.325), ink.detailStroke(_peach, 0.018));

  // Ingredient lines with bullets.
  for (var i = 0; i < 4; i++) {
    final y = 0.47 + i * 0.085;
    canvas.drawCircle(Offset(0.31, y), 0.017, ink.detail(i.isEven ? _orange : _lightGreen));
    canvas.drawLine(Offset(0.36, y), Offset(i == 3 ? 0.52 : 0.64, y), ink.detailStroke(_peach, 0.02));
  }

  // Wooden spoon across the lower right corner.
  canvas.save();
  canvas.translate(0.69, 0.66);
  canvas.rotate(-math.pi / 5);
  final spoonPaint = ink.base(_wood);
  canvas.drawOval(const Rect.fromLTRB(-0.055, -0.21, 0.055, -0.06), spoonPaint);
  canvas.drawRRect(
    RRect.fromRectAndRadius(const Rect.fromLTRB(-0.018, -0.08, 0.018, 0.22), const Radius.circular(0.018)),
    spoonPaint,
  );
  // Inner hollow of the spoon.
  canvas.drawOval(const Rect.fromLTRB(-0.032, -0.185, 0.032, -0.085), ink.detail(const Color(0xFFE29A63)));
  canvas.restore();
}

// ---------------------------------------------------------------- plate

/// Top view of a plate with salad (leaves, tomato, lemon) between a fork and a knife.
void _paintPlate(Canvas canvas, _Ink ink) {
  _saladPlate(canvas, ink);

  // Fork on the left, knife on the right.
  _fork(canvas, ink.base(_white), x: 0.17, top: 0.30, bottom: 0.72);
  final knife = Path()
    ..moveTo(0.82, 0.30)
    ..quadraticBezierTo(0.865, 0.36, 0.855, 0.50)
    ..lineTo(0.84, 0.50)
    ..lineTo(0.84, 0.72)
    ..arcToPoint(const Offset(0.80, 0.72), radius: const Radius.circular(0.02))
    ..lineTo(0.80, 0.33)
    ..quadraticBezierTo(0.80, 0.30, 0.82, 0.30)
    ..close();
  canvas.drawPath(knife, ink.base(_white));
}

/// Plate with salad (leaves, tomatoes, lemon), centered at (0.5, 0.5) with
/// radius 0.25; transform the canvas to place it elsewhere.
void _saladPlate(Canvas canvas, _Ink ink) {
  const c = Offset(0.5, 0.5);
  canvas.drawCircle(c, 0.25, ink.base(_white));
  canvas.drawCircle(c, 0.185, ink.base(_cream));
  canvas.drawCircle(c, 0.185, ink.detailStroke(_peach, 0.01));

  // Lettuce leaves.
  _leaf(canvas, ink.detail(_green), const Offset(0.43, 0.47), 0.21, -0.7);
  _leaf(canvas, ink.detail(_lightGreen), const Offset(0.555, 0.445), 0.20, 0.55);
  _leaf(canvas, ink.detail(_green), const Offset(0.52, 0.58), 0.18, 2.9);
  _leaf(canvas, ink.detail(_lightGreen), const Offset(0.42, 0.575), 0.15, 2.2);
  // Tomato slices.
  for (final p in const [Offset(0.585, 0.56), Offset(0.41, 0.40), Offset(0.47, 0.525)]) {
    canvas.drawCircle(p, 0.048, ink.detail(_red));
    canvas.drawCircle(p, 0.03, ink.detail(const Color(0xFFFF8A80)));
  }
  // Lemon slice.
  canvas.drawCircle(const Offset(0.555, 0.385), 0.042, ink.detail(_yellow));
  canvas.drawCircle(const Offset(0.555, 0.385), 0.027, ink.detail(const Color(0xFFFFE082)));
}

void _leaf(Canvas canvas, Paint paint, Offset center, double length, double angle) {
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(angle);
  final half = length / 2;
  canvas.drawPath(
    Path()
      ..moveTo(-half, 0)
      ..quadraticBezierTo(0, -length * 0.42, half, 0)
      ..quadraticBezierTo(0, length * 0.42, -half, 0)
      ..close(),
    paint,
  );
  canvas.restore();
}
