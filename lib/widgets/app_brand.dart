import 'package:flutter/material.dart';

/// Brand header with app logo and title.
/// Attempts to load `assets/icons/app_logo.png` and falls back to
/// `assets/icons/dreamflow_icon.jpg` if the custom logo isn't available yet.
class AppBrand extends StatelessWidget {
  final String title;
  final double logoSize;
  const AppBrand({super.key, this.title = 'Pagos de Factura', this.logoSize = 28});

  @override
  Widget build(BuildContext context) {
    final textStyle = Theme.of(context).textTheme.titleLarge;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.asset(
          'assets/icons/app_logo.png',
          width: logoSize,
          height: logoSize,
          fit: BoxFit.cover,
          errorBuilder: (ctx, error, stack) {
            return Image.asset('assets/icons/dreamflow_icon.jpg', width: logoSize, height: logoSize, fit: BoxFit.cover);
          },
        ),
      ),
      const SizedBox(width: 10),
      Text(title, style: textStyle?.copyWith(fontWeight: FontWeight.w700)),
    ]);
  }
}
