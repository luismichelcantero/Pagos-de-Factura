import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pago_de_facturas/theme.dart';
import 'package:pago_de_facturas/widgets/app_brand.dart';
import 'package:pago_de_facturas/widgets/app_top_bar.dart';
import 'package:pago_de_facturas/nav.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppTopBar(titleWidget: AppBrand()),
      body: SingleChildScrollView(
        padding: AppSpacing.paddingLg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header con saludo
            _buildWelcomeSection(context),
            const SizedBox(height: 32),
            
            // Acciones principales - Grid 2x2
            Text(
              'Acciones principales',
              style: context.textStyles.titleLarge?.semiBold.withColor(
                Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 16),
            _buildPrimaryActionsGrid(context),
            
            const SizedBox(height: 32),
            
            // Acciones secundarias
            Text(
              'Gestión y configuración',
              style: context.textStyles.titleMedium?.semiBold.withColor(
                Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            _buildSecondaryActionsList(context),
          ],
        ),
      ),
    );
  }

  Widget _buildWelcomeSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Panel principal',
          style: context.textStyles.headlineMedium?.bold.withColor(
            Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }

  Widget _buildPrimaryActionsGrid(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 16,
      crossAxisSpacing: 16,
      childAspectRatio: 1.1,
      children: [
        _PrimaryActionCard(
          icon: Icons.add_card,
          label: 'Nuevo Pago',
          gradient: const LinearGradient(
            colors: [Color(0xFF0066FF), Color(0xFF4D94FF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          onTap: () => context.push(AppRoutes.tableNew),
        ),
        _PrimaryActionCard(
          icon: Icons.account_balance_wallet,
          label: 'Estado de Cuenta',
          gradient: const LinearGradient(
            colors: [Color(0xFF00C853), Color(0xFF69F0AE)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          onTap: () => context.push(AppRoutes.accountManagement),
        ),
        _PrimaryActionCard(
          icon: Icons.people,
          label: 'Clientes',
          gradient: const LinearGradient(
            colors: [Color(0xFF5E35B1), Color(0xFF9575CD)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          onTap: () => context.push(AppRoutes.clients),
        ),
        _PrimaryActionCard(
          icon: Icons.history_rounded,
          label: 'Historial',
          gradient: const LinearGradient(
            colors: [Color(0xFF546E7A), Color(0xFF90A4AE)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          onTap: () => context.push(AppRoutes.history),
        ),
      ],
    );
  }

  Widget _buildSecondaryActionsList(BuildContext context) {
    return Column(
      children: [
        _SecondaryActionTile(
          icon: Icons.settings,
          label: 'Ajustes',
          iconColor: BrandColors.blue,
          onTap: () => context.push(AppRoutes.settings),
        ),
        _SecondaryActionTile(
          icon: Icons.help_outline,
          label: 'Ayuda',
          iconColor: Colors.orange,
          onTap: () => context.push(AppRoutes.help),
        ),
        _SecondaryActionTile(
          icon: Icons.info_outline,
          label: 'Acerca de',
          iconColor: Colors.purple,
          onTap: () => context.push(AppRoutes.about),
        ),
      ],
    );
  }
}

/// Card de acción principal con gradiente
class _PrimaryActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final Gradient gradient;
  final VoidCallback onTap;

  const _PrimaryActionCard({
    required this.icon,
    required this.label,
    required this.gradient,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: gradient.colors.first.withValues(alpha: 0.4),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(
                    icon,
                    size: 34,
                    color: Colors.white,
                  ),
                ),
                const Spacer(),
                Text(
                  label,
                  style: context.textStyles.titleMedium?.bold.withColor(Colors.white).copyWith(
                    letterSpacing: 0.2,
                    shadows: [
                      Shadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        offset: const Offset(0, 1),
                        blurRadius: 2,
                      ),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tile de acción secundaria más simple
class _SecondaryActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color iconColor;
  final VoidCallback onTap;

  const _SecondaryActionTile({
    required this.icon,
    required this.label,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: iconColor, size: 24),
        ),
        title: Text(
          label,
          style: context.textStyles.titleMedium?.semiBold,
        ),
        trailing: Icon(
          Icons.arrow_forward_ios,
          size: 16,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        onTap: onTap,
      ),
    );
  }
}
