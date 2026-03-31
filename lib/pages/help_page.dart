import 'package:flutter/material.dart';
import 'package:pago_de_facturas/theme.dart';
import 'package:pago_de_facturas/widgets/app_top_bar.dart';

/// Pantalla de ayuda con guías sobre cómo usar la aplicación
class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppTopBar(
        title: 'Ayuda',
        showBack: true,
      ),
      body: SingleChildScrollView(
        padding: AppSpacing.paddingLg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSection(
              context,
              icon: Icons.info_outline,
              title: '¿Qué es esta aplicación?',
              content: 'Aplicación profesional diseñada para la gestión de pagos, control de clientes y conciliación de operaciones financieras. Permite llevar un seguimiento claro de negocios, abonos y balances en tiempo real.',
            ),
            const SizedBox(height: 16),
            
            _buildSection(
              context,
              icon: Icons.lightbulb_outline,
              title: 'Conceptos clave',
              content: null,
              children: [
                _buildConceptItem(
                  context,
                  title: 'Negocio',
                  description: 'Conjunto de operaciones financieras abiertas con un cliente, que se mantienen activas hasta que el saldo alcanza cero o se cierra manualmente.',
                ),
                _buildConceptItem(
                  context,
                  title: 'Tabla',
                  description: 'Registro de operaciones de pago generadas dentro de un negocio, donde se detallan beneficiarios, montos, porcentajes y resultados finales según la moneda correspondiente.',
                ),
                _buildConceptItem(
                  context,
                  title: 'Abono',
                  description: 'Pago realizado por el cliente que se aplica al negocio abierto. El sistema puede distribuir automáticamente el abono entre una o varias tablas, pero el abono pertenece al negocio, no a una tabla específica.',
                ),
                _buildConceptItem(
                  context,
                  title: 'Residual',
                  description: 'Saldo pendiente que puede quedar registrado cuando un negocio se cierra manualmente sin alcanzar un balance exacto de cero. Este valor se conserva para control y seguimiento.',
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            _buildSection(
              context,
              icon: Icons.assignment_outlined,
              title: 'Flujo de uso',
              content: null,
              children: [
                _buildStepItem(context, step: '1', text: 'Crear cliente'),
                _buildStepItem(context, step: '2', text: 'Crear tabla (genera deuda)'),
                _buildStepItem(context, step: '3', text: 'Registrar abonos'),
                _buildStepItem(context, step: '4', text: 'El sistema aplica automáticamente los pagos'),
                _buildStepItem(context, step: '5', text: 'Cerrar negocio cuando el saldo sea cero o manualmente'),
              ],
            ),
            const SizedBox(height: 16),
            
            _buildSection(
              context,
              icon: Icons.check_circle_outline,
              title: 'Estados',
              content: null,
              children: [
                _buildStatusItem(
                  context,
                  status: 'ABIERTO',
                  description: 'El negocio mantiene un saldo distinto de cero',
                  color: Colors.orange,
                ),
                _buildStatusItem(
                  context,
                  status: 'CERRADO',
                  description: 'El negocio ha sido liquidado o cerrado manualmente',
                  color: Colors.green,
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            _buildSection(
              context,
              icon: Icons.picture_as_pdf_outlined,
              title: 'Exportaciones',
              content: null,
              children: [
                _buildExportItem(context, text: 'Estados de cuenta'),
                _buildExportItem(context, text: 'Detalles de pagos'),
                _buildExportItem(context, text: 'Resumen de negocios'),
                _buildExportItem(context, text: 'Formato profesional para uso administrativo o presentación'),
              ],
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? content,
    List<Widget>? children,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: BrandColors.blue.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: BrandColors.blue, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: context.textStyles.titleMedium?.semiBold.withColor(
                      Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            if (content != null) ...[
              const SizedBox(height: 12),
              Text(
                content,
                style: context.textStyles.bodyMedium?.withColor(
                  Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (children != null) ...[
              const SizedBox(height: 12),
              ...children,
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildConceptItem(BuildContext context, {required String title, required String description}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 4),
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: BrandColors.blue,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: context.textStyles.bodyMedium?.withColor(
                  Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                children: [
                  TextSpan(
                    text: '$title: ',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextSpan(text: description),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepItem(BuildContext context, {required String step, required String text}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: BrandColors.blue,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              step,
              style: context.textStyles.bodySmall?.semiBold.withColor(Colors.white),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                text,
                style: context.textStyles.bodyMedium?.withColor(
                  Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusItem(BuildContext context, {required String status, required String description, required Color color}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: color.withValues(alpha: 0.3)),
            ),
            child: Text(
              status,
              style: context.textStyles.labelSmall?.semiBold.withColor(color),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                description,
                style: context.textStyles.bodyMedium?.withColor(
                  Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExportItem(BuildContext context, {required String text}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(
            Icons.check_circle,
            color: Colors.green,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: context.textStyles.bodyMedium?.withColor(
                Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
