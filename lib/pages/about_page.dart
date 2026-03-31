import 'package:flutter/material.dart';
import 'package:pago_de_facturas/theme.dart';
import 'package:pago_de_facturas/widgets/app_top_bar.dart';

/// Pantalla Acerca de con información de la aplicación y el autor
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final currentYear = DateTime.now().year;
    
    return Scaffold(
      appBar: const AppTopBar(
        title: 'Acerca de',
        showBack: true,
      ),
      body: SingleChildScrollView(
        padding: AppSpacing.paddingLg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(height: 32),
            
            // Ícono de la app
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [BrandColors.blue, BrandColors.blue.withValues(alpha: 0.6)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: BrandColors.blue.withValues(alpha: 0.3),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: const Icon(
                Icons.account_balance_wallet,
                size: 64,
                color: Colors.white,
              ),
            ),
            
            const SizedBox(height: 24),
            
            // Nombre de la aplicación
            Text(
              'Pagos de Factura',
              style: context.textStyles.headlineMedium?.bold.withColor(
                Theme.of(context).colorScheme.onSurface,
              ),
              textAlign: TextAlign.center,
            ),
            
            const SizedBox(height: 8),
            
            // Versión
            Text(
              'Versión 1.0.0',
              style: context.textStyles.bodyMedium?.withColor(
                Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            
            const SizedBox(height: 32),
            
            // Card con descripción de la app
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.description_outlined,
                          color: BrandColors.blue,
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Descripción',
                          style: context.textStyles.titleMedium?.semiBold.withColor(
                            Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Aplicación profesional para la gestión y control de operaciones financieras, desarrollada para optimizar el seguimiento de pagos, clientes y balances en entornos comerciales.',
                      style: context.textStyles.bodyMedium?.withColor(
                        Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            
            const SizedBox(height: 16),
            
            // Card con información del autor
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.person_outline,
                          color: BrandColors.blue,
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Autor',
                          style: context.textStyles.titleMedium?.semiBold.withColor(
                            Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    
                    // Nombre del autor
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: BrandColors.blue.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Luis Michael Cantero Almarales',
                            style: context.textStyles.titleSmall?.semiBold.withColor(
                              Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Ingeniero Eléctrico',
                            style: context.textStyles.bodyMedium?.withColor(
                              BrandColors.blue,
                            ),
                          ),
                        ],
                      ),
                    ),
                    
                    const SizedBox(height: 12),
                    
                    Text(
                      'Desarrollador de esta aplicación, enfocado en la creación de soluciones tecnológicas para la automatización de procesos financieros y control administrativo.',
                      style: context.textStyles.bodyMedium?.withColor(
                        Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            
            const SizedBox(height: 32),
            
            // Footer con año
            Text(
              '© $currentYear - Todos los derechos reservados',
              style: context.textStyles.bodySmall?.withColor(
                Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
              ),
              textAlign: TextAlign.center,
            ),
            
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}
