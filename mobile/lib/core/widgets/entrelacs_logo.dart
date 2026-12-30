import 'package:flutter/material.dart';
import '../models/sama_models.dart';
import '../theme/app_theme.dart';
import 'sama_fabric_image.dart';

/// Emblème officiel Sama Sagnsé — Option 08 « L'Entrelacs S »
/// Charge l'image haute définition `assets/images/logo-mark.png` avec repli vectoriel.
class EntrelacsLogo extends StatelessWidget {
  const EntrelacsLogo({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        'assets/images/logo-mark.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => CustomPaint(painter: _EntrelacsPainter()),
      ),
    );
  }
}

class _EntrelacsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 120.0;
    canvas.save();
    canvas.scale(scale, scale);

    final terracottaPaint = Paint()
      ..color = SamaSagnsePalette.terracotta
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9.0
      ..strokeCap = StrokeCap.round;

    final goldPaint = Paint()
      ..color = SamaSagnsePalette.satinGold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9.0
      ..strokeCap = StrokeCap.round;

    final ribbon1 = Path()
      ..moveTo(78, 24)
      ..cubicTo(61, 16, 36, 22, 36, 41)
      ..cubicTo(36, 58, 76, 61, 76, 80)
      ..cubicTo(76, 96, 53, 103, 36, 95);

    final ribbon2 = Path()
      ..moveTo(84, 29)
      ..cubicTo(67, 21, 44, 28, 44, 46)
      ..cubicTo(44, 63, 84, 66, 84, 84)
      ..cubicTo(84, 100, 60, 106, 43, 98);

    final overCross = Path()
      ..moveTo(42, 48)
      ..cubicTo(48, 55, 62, 59, 69, 65);

    canvas.drawPath(ribbon1, terracottaPaint);
    canvas.drawPath(ribbon2, goldPaint);
    canvas.drawPath(overCross, terracottaPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Carte produit Sama Sagnsé : Surface Blanc Pur #FFFFFF, coins 10px,
/// photo en ratio 4:5 (tissu porté), badge Nouveau Terracotta & statut stock.
class FabricProductCard extends StatelessWidget {
  const FabricProductCard({
    super.key,
    required this.product,
    required this.onTap,
  });

  final FabricProduct product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    color: SamaSagnsePalette.pureLinen,
                    child: SamaFabricImage(source: product.primaryImageUrl),
                  ),
                  if (product.isNewArrival)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: SamaSagnsePalette.terracotta,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'NOUVEAU',
                          style: TextStyle(
                            color: SamaSagnsePalette.pureWhite,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    bottom: 8,
                    left: 8,
                    child: _StockPill(product: product),
                  ),
                  if (product.videos.isNotEmpty)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: SamaSagnsePalette.ebony.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.play_arrow_rounded,
                              size: 13,
                              color: SamaSagnsePalette.satinGold,
                            ),
                            Text(
                              'Vidéo',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    product.categoryName.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(fontSize: 10),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: SamaSagnseTheme.serifFontFamily,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: SamaSagnsePalette.ebony,
                      height: 1.2,
                    ),
                  ),
                  if (product.colors.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      product.colors.join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: SamaSagnsePalette.taupeGrey,
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text.rich(
                    TextSpan(
                      text: formatFcfa(product.priceFcfa),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: SamaSagnsePalette.ebony,
                      ),
                      children: [
                        TextSpan(
                          text: ' / ${product.unitLabel}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w400,
                            color: SamaSagnsePalette.taupeGrey,
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StockPill extends StatelessWidget {
  const _StockPill({required this.product});
  final FabricProduct product;

  @override
  Widget build(BuildContext context) {
    final Color dotColor;
    final String label;
    if (!product.inStock) {
      dotColor = SamaSagnsePalette.statusDanger;
      label = 'Rupture';
    } else if (product.isLowStock) {
      dotColor = SamaSagnsePalette.statusWarning;
      label = 'Stock limité';
    } else {
      dotColor = SamaSagnsePalette.statusSuccess;
      label = 'En stock';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: SamaSagnsePalette.pureWhite.withOpacity(0.94),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: SamaSagnsePalette.sandBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: dotColor,
            ),
          ),
        ],
      ),
    );
  }
}
