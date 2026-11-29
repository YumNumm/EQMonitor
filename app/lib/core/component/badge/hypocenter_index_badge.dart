import 'package:eqmonitor/core/designsystem/extensions/typography_theme_extension.dart';
import 'package:material_ui/material_ui.dart';

class const HypocenterIndexBadge({
  required final String index,
  required final double size,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$index件目',
      excludeSemantics: true,
      child: CustomPaint(
        size: Size.square(size),
        painter: _HypocenterIndexBadgeCustomPainter(index: index),
      ),
    );
  }
}

class const _HypocenterIndexBadgeCustomPainter({required final String index})
    extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const HypocenterIndexBadgePainter().paint(
      canvas: canvas,
      index: index,
      rect: Offset.zero & size,
    );
  }

  @override
  bool shouldRepaint(_HypocenterIndexBadgeCustomPainter oldDelegate) =>
      oldDelegate.index != index;
}

class const HypocenterIndexBadgePainter() {
  static const backgroundColor = Color.fromRGBO(84, 84, 84, 1);
  static const borderColor = Color.fromRGBO(255, 255, 255, 0.85);
  static const foregroundColor = Colors.white;

  // Google Sans Code の数字の高さ（OS/2 sCapHeight 1432 / unitsPerEm 2000）。
  // 行ボックスで中央寄せすると ascent が大きい分だけ数字が上にずれるため、数字の高さで寄せる。
  static const _digitHeightPerFontSize = 0.716;

  void paint({
    required Canvas canvas,
    required String index,
    required Rect rect,
  }) {
    final side = rect.shortestSide;
    final borderWidth = side * 0.06;
    final square = RRect.fromRectAndRadius(
      rect.deflate(borderWidth / 2),
      Radius.circular(side * 0.2),
    );
    canvas
      ..drawRRect(square, Paint()..color = backgroundColor)
      ..drawRRect(
        square,
        Paint()
          ..color = borderColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = borderWidth,
      );

    final (:textPainter, :scale) = layoutDigits(index: index, side: side);
    final baseline = textPainter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    canvas
      ..save()
      ..translate(rect.center.dx, rect.center.dy)
      ..scale(scale);
    textPainter.paint(
      canvas,
      Offset(
        -textPainter.width / 2,
        side * 0.68 * _digitHeightPerFontSize / 2 - baseline,
      ),
    );
    canvas.restore();
    textPainter.dispose();
  }

  ({TextPainter textPainter, double scale}) layoutDigits({
    required String index,
    required double side,
  }) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: index,
        style: TextStyle(
          fontFamily: codeFontFamily,
          fontSize: side * 0.68,
          height: 1,
          fontWeight: FontWeight.w800,
          fontVariations: const [FontVariation.weight(800)],
          letterSpacing: 0,
          color: foregroundColor,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final maxTextWidth = side * 0.78;
    return (
      textPainter: textPainter,
      scale: textPainter.width > maxTextWidth
          ? maxTextWidth / textPainter.width
          : 1.0,
    );
  }
}
