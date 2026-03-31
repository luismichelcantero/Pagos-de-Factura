import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pago_de_facturas/theme.dart';

/// A consistent, modern top bar used across the app.
/// - Dark surface background (in dark mode) / tinted surface (in light mode)
/// - Title uses titleLarge style
/// - Back arrow and action icons use brand blue
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  final String? title;
  final Widget? titleWidget;
  final bool showBack;
  final List<Widget>? actions;

  const AppTopBar({super.key, this.title, this.titleWidget, this.showBack = false, this.actions});

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: scheme.onSurface);
    final canGoBack = showBack && Navigator.canPop(context);
    return AppBar(
      automaticallyImplyLeading: false,
      centerTitle: true,
      titleSpacing: 8,
      backgroundColor: AppBarTheme.of(context).backgroundColor,
      title: titleWidget ?? (title != null ? Text(title!, style: t, overflow: TextOverflow.ellipsis, maxLines: 1) : null),
      leading: canGoBack
          ? IconButton(
              onPressed: () => context.pop(),
              icon: const Icon(Icons.arrow_back),
              tooltip: 'Atrás',
            )
          : null,
      actions: actions,
    );
  }
}
