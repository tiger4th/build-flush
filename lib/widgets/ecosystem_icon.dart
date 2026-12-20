import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/cache_item.dart';

/// エコシステムに応じたアイコンを描画（Flutter のみ単色シェブロンロゴをカスタム描画）
class EcosystemIcon extends StatelessWidget {
  const EcosystemIcon({
    super.key,
    required this.ecosystem,
    required this.size,
    required this.color,
  });

  final CacheEcosystem ecosystem;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (ecosystem == CacheEcosystem.flutter) {
      return Center(
        widthFactor: 1,
        heightFactor: 1,
        child: SizedBox.square(
          dimension: size,
          child: CustomPaint(
            painter: _FlutterChevronPainter(color: color),
          ),
        ),
      );
    }

    return Icon(
      ecosystem.icon,
      size: size,
      color: color,
    );
  }
}

class _FlutterChevronPainter extends CustomPainter {
  const _FlutterChevronPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // ジオメトリの実バウンディングボックス:
    // X: 9.8..156.2 (width 146.4, center 83.0)
    // Y: 10.4..191.6 (height 181.2, center 101.0)
    // Material Icons の光学サイズ（約 18/24 = 75%）に合わせて縮小し中央揃えする
    const geoHeight = 181.2;
    const geoCenterX = 83.0;
    const geoCenterY = 101.0;
    final scale = (math.min(size.width, size.height) * 0.75) / geoHeight;
    final canvasCenterX = size.width / 2;
    final canvasCenterY = size.height / 2;

    Offset pt(double x, double y) => Offset(
          canvasCenterX + (x - geoCenterX) * scale,
          canvasCenterY + (y - geoCenterY) * scale,
        );

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // 上部斜め帯
    final upperBand = Path()
      ..moveTo(pt(37.7, 128.9).dx, pt(37.7, 128.9).dy)
      ..lineTo(pt(9.8, 101.0).dx, pt(9.8, 101.0).dy)
      ..lineTo(pt(100.4, 10.4).dx, pt(100.4, 10.4).dy)
      ..lineTo(pt(156.2, 10.4).dx, pt(156.2, 10.4).dy)
      ..close();

    // 下部シェブロン
    final lowerChevron = Path()
      ..moveTo(pt(100.4, 94.0).dx, pt(100.4, 94.0).dy)
      ..lineTo(pt(156.2, 94.0).dx, pt(156.2, 94.0).dy)
      ..lineTo(pt(107.4, 142.8).dx, pt(107.4, 142.8).dy)
      ..lineTo(pt(156.2, 191.6).dx, pt(156.2, 191.6).dy)
      ..lineTo(pt(100.4, 191.6).dx, pt(100.4, 191.6).dy)
      ..lineTo(pt(51.6, 142.8).dx, pt(51.6, 142.8).dy)
      ..close();

    canvas.drawPath(upperBand, paint);
    canvas.drawPath(lowerChevron, paint);
  }

  @override
  bool shouldRepaint(covariant _FlutterChevronPainter oldDelegate) =>
      oldDelegate.color != color;
}
