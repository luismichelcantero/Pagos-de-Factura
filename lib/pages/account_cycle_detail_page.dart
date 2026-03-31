import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:pago_de_facturas/models/account_cycle.dart';
import 'package:pago_de_facturas/models/client_ledger_entry.dart';
import 'package:pago_de_facturas/services/export_service.dart';
import 'package:pago_de_facturas/services/account_cycle_service.dart';
import 'package:pago_de_facturas/theme.dart';
import 'package:pago_de_facturas/utils/formatting.dart';
import 'package:pago_de_facturas/widgets/app_top_bar.dart';

/// Página de detalle de un ciclo de estado de cuenta
/// 
/// Muestra toda la información del ciclo incluyendo:
/// - Cabecera con estado y fechas
/// - Resumen financiero
/// - Tablas incluidas en el ciclo
/// - Movimientos cronológicos
/// - Sección de pagos y aplicaciones
class AccountCycleDetailPage extends StatelessWidget {
  final AccountCycle cycle;

  const AccountCycleDetailPage({super.key, required this.cycle});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppTopBar(
        title: 'Detalle del Negocio',
        showBack: true,
        actions: [
          if (cycle.isOpen && cycle.netBalance.abs() >= 0.0001)
            IconButton(
              icon: const Icon(Icons.lock_clock),
              tooltip: 'Cerrar negocio',
              onPressed: () => _closeManually(context),
            ),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            tooltip: 'Exportar PDF',
            onPressed: () => _exportCyclePdf(context),
          ),
          IconButton(
            icon: const Icon(Icons.image),
            tooltip: 'Exportar Imagen',
            onPressed: () => _exportCycleImage(context),
          ),
        ],
      ),
      body: ListView(
        padding: AppSpacing.paddingLg,
        children: [
          // 1. RESUMEN DEL NEGOCIO
          _buildSectionTitle(context, 'Resumen del negocio'),
          const SizedBox(height: 16),
          _buildHeaderCard(context),
          const SizedBox(height: 32),
          
          // 2. RESUMEN FINANCIERO
          _buildSectionTitle(context, 'Resumen financiero'),
          const SizedBox(height: 16),
          _buildFinancialSummaryCard(context),
          const SizedBox(height: 32),
          
          // 3. TABLAS DEL NEGOCIO
          if (cycle.tablesSummary.isNotEmpty) ...[
            _buildSectionTitle(context, 'Tablas del negocio'),
            const SizedBox(height: 16),
            _buildTablesSection(context),
            const SizedBox(height: 32),
          ],
          
          // 4. ABONOS Y APLICACIONES
          _buildSectionTitle(context, 'Abonos y aplicaciones'),
          const SizedBox(height: 16),
          _buildPaymentsSection(context),
          const SizedBox(height: 32),
          
          // 5. MOVIMIENTOS
          _buildSectionTitle(context, 'Movimientos'),
          const SizedBox(height: 16),
          _buildMovementsSection(context),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 24,
          decoration: BoxDecoration(
            color: BrandColors.blue,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: context.textStyles.titleLarge?.bold.withColor(
            Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }

  Widget _buildHeaderCard(BuildContext context) {
    final statusColor = cycle.isOpen ? BrandColors.orange : BrandColors.green;
    String statusLabel = cycle.isOpen ? 'ABIERTO' : 'CERRADO';
    String? closureTypeLabel;
    if (cycle.isClosed) {
      closureTypeLabel = cycle.closureType == 'MANUAL' ? 'Cierre manual' : 'Liquidado';
    }
    
    String balanceLabel;
    Color balanceColor;
    IconData balanceIcon;
    if (cycle.netBalance.abs() < 0.0001) {
      balanceLabel = 'SALDO LIQUIDADO';
      balanceColor = BrandColors.green;
      balanceIcon = Icons.check_circle;
    } else if (cycle.netBalance > 0) {
      balanceLabel = 'SALDO PENDIENTE';
      balanceColor = BrandColors.orange;
      balanceIcon = Icons.trending_up;
    } else {
      balanceLabel = 'DEUDA PENDIENTE';
      balanceColor = BrandColors.blue;
      balanceIcon = Icons.trending_down;
    }

    return Card(
      child: Column(
        children: [
          // Header con borde de color
          Container(
            padding: AppSpacing.paddingLg,
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: statusColor, width: 4),
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        cycle.clientName,
                        style: context.textStyles.headlineMedium?.bold,
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: statusColor,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            statusLabel,
                            style: context.textStyles.labelMedium?.bold.withColor(Colors.white),
                          ),
                        ),
                        if (closureTypeLabel != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            closureTypeLabel,
                            style: context.textStyles.bodySmall?.withColor(BrandColors.gray500),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: BrandColors.blue.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: BrandColors.blue, width: 1),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.monetization_on, size: 18, color: BrandColors.blue),
                          const SizedBox(width: 6),
                          Text(
                            cycle.currency,
                            style: context.textStyles.labelLarge?.bold.withColor(BrandColors.blue),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          
          // Información de fechas
          Container(
            padding: AppSpacing.paddingLg,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(16),
                bottomRight: Radius.circular(16),
              ),
            ),
            child: Column(
              children: [
                _buildInfoRow(
                  context,
                  icon: Icons.calendar_today,
                  label: 'Apertura',
                  value: Formatters.date(cycle.openedAt),
                ),
                if (cycle.lastActivityDate != null && cycle.lastActivityDate != cycle.openedAt)
                  _buildInfoRow(
                    context,
                    icon: Icons.update,
                    label: 'Última actividad',
                    value: Formatters.date(cycle.lastActivityDate!),
                  ),
                if (cycle.closedAt != null)
                  _buildInfoRow(
                    context,
                    icon: Icons.event_available,
                    label: 'Cierre',
                    value: Formatters.date(cycle.closedAt!),
                  ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: balanceColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: balanceColor.withValues(alpha: 0.4), width: 1.5),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(balanceIcon, color: balanceColor, size: 24),
                      const SizedBox(width: 12),
                      Text(
                        balanceLabel,
                        style: TextStyle(
                          color: balanceColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(BuildContext context, {required IconData icon, required String label, required String value}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: BrandColors.gray500),
          const SizedBox(width: 12),
          Text(
            '$label:',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 14,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: context.textStyles.bodyMedium?.semiBold,
          ),
        ],
      ),
    );
  }

  Widget _buildFinancialSummaryCard(BuildContext context) {
    String balanceLabel;
    Color balanceColor;
    if (cycle.netBalance.abs() < 0.0001) {
      balanceLabel = 'SALDO LIQUIDADO';
      balanceColor = BrandColors.green;
    } else if (cycle.netBalance > 0) {
      balanceLabel = 'SALDO PENDIENTE';
      balanceColor = BrandColors.orange;
    } else {
      balanceLabel = 'DEUDA PENDIENTE';
      balanceColor = BrandColors.blue;
    }

    return Card(
      elevation: 2,
      shadowColor: Colors.black.withValues(alpha: 0.08),
      child: Column(
        children: [
          // Tres columnas principales
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Theme.of(context).colorScheme.surface,
                  Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                ],
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildFinancialColumn(
                    label: 'TOTAL',
                    amount: cycle.totalCharges,
                    currency: cycle.currency,
                    color: BrandColors.orange,
                    icon: Icons.receipt_long,
                  ),
                ),
                Container(
                  width: 1,
                  height: 80,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Theme.of(context).colorScheme.outline.withValues(alpha: 0.1),
                        Theme.of(context).colorScheme.outline.withValues(alpha: 0.4),
                        Theme.of(context).colorScheme.outline.withValues(alpha: 0.1),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: _buildFinancialColumn(
                    label: 'APLICADO',
                    amount: cycle.totalPayments + cycle.totalBalanceApplied,
                    currency: cycle.currency,
                    color: BrandColors.green,
                    icon: Icons.check_circle,
                  ),
                ),
                Container(
                  width: 1,
                  height: 80,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Theme.of(context).colorScheme.outline.withValues(alpha: 0.1),
                        Theme.of(context).colorScheme.outline.withValues(alpha: 0.4),
                        Theme.of(context).colorScheme.outline.withValues(alpha: 0.1),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: _buildFinancialColumn(
                    label: 'SALDO',
                    amount: cycle.netBalance,
                    currency: cycle.currency,
                    color: balanceColor,
                    icon: cycle.netBalance.abs() < 0.0001
                        ? Icons.check_circle
                        : cycle.netBalance > 0
                            ? Icons.trending_up
                            : Icons.trending_down,
                  ),
                ),
              ],
            ),
          ),
          
          // Interpretación del saldo
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: balanceColor.withValues(alpha: 0.12),
              border: Border(
                top: BorderSide(
                  color: balanceColor.withValues(alpha: 0.3),
                  width: 1,
                ),
              ),
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(16),
                bottomRight: Radius.circular(16),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  cycle.netBalance.abs() < 0.0001
                      ? Icons.verified
                      : cycle.netBalance > 0
                          ? Icons.warning_amber
                          : Icons.info,
                  color: balanceColor,
                  size: 22,
                ),
                const SizedBox(width: 12),
                Text(
                  balanceLabel,
                  style: TextStyle(
                    color: balanceColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFinancialColumn({
    required String label,
    required double amount,
    required String currency,
    required Color color,
    required IconData icon,
  }) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 28),
        ),
        const SizedBox(height: 12),
        Text(
          label,
          softWrap: false,
          overflow: TextOverflow.visible,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: BrandColors.gray500,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            currency == 'USD' ? Formatters.usd(amount.abs()) : Formatters.cup(amount.abs()),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: color,
              fontSize: 18,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.5,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTablesSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...cycle.tablesSummary.map((table) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildTableCard(context, table),
        )),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.table_chart, color: BrandColors.blue, size: 20),
                    const SizedBox(width: 12),
                    Text(
                      'Total de tablas',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
                Text(
                  '${cycle.tableCount}',
                  style: TextStyle(
                    color: BrandColors.blue,
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTableCard(BuildContext context, TableSummary table) {
    final isOpen = table.isOpen;
    final statusColor = isOpen ? BrandColors.orange : BrandColors.green;

    return Card(
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: statusColor, width: 4),
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        table.tableName,
                        style: context.textStyles.titleMedium?.bold,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        Formatters.date(table.date),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: statusColor, width: 1),
                  ),
                  child: Text(
                    table.status,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: statusColor,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          
          // Detalles financieros
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(16),
                bottomRight: Radius.circular(16),
              ),
            ),
            child: Column(
              children: [
                _buildTableRow('Total', table.totalAmount, cycle.currency, BrandColors.orange),
                const SizedBox(height: 8),
                _buildTableRow('Aplicado', table.appliedAmount, cycle.currency, BrandColors.green),
                const SizedBox(height: 8),
                _buildTableRow(
                  'Restante',
                  table.remainingAmount,
                  cycle.currency,
                  isOpen ? BrandColors.orange : BrandColors.gray500,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableRow(String label, double amount, String currency, Color color) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          flex: 3,
          child: Text(
            label,
            style: TextStyle(
              color: BrandColors.gray500,
              fontSize: 14,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              currency == 'USD' ? Formatters.usd(amount) : Formatters.cup(amount),
              textAlign: TextAlign.right,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentsSection(BuildContext context) {
    final payments = cycle.movements
        .where((m) => m.type == ClientMovementType.paymentReceived || m.type == ClientMovementType.balanceApplied)
        .toList();

    if (payments.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Center(
            child: Column(
              children: [
                Icon(
                  Icons.inbox,
                  size: 48,
                  color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                ),
                const SizedBox(height: 12),
                Text(
                  'No hay abonos registrados',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Timeline de pagos
        Card(
          child: Column(
            children: payments.asMap().entries.map((entry) {
              final index = entry.key;
              final payment = entry.value;
              final isLast = index == payments.length - 1;
              return _buildPaymentItem(context, payment, isLast);
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        
        // Total abonado
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: BrandColors.green.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: BrandColors.green.withValues(alpha: 0.3), width: 1.5),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.check_circle, color: BrandColors.green, size: 24),
                  const SizedBox(width: 12),
                  Text(
                    'Total abonado',
                    style: TextStyle(
                      color: BrandColors.green,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    cycle.currency == 'USD' 
                      ? Formatters.usd(cycle.totalPayments + cycle.totalBalanceApplied) 
                      : Formatters.cup(cycle.totalPayments + cycle.totalBalanceApplied),
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: BrandColors.green,
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentItem(BuildContext context, ClientLedgerEntry payment, bool isLast) {
    final color = payment.type == ClientMovementType.paymentReceived
        ? BrandColors.green
        : BrandColors.blue;
    final icon = payment.type == ClientMovementType.paymentReceived
        ? Icons.payment
        : Icons.account_balance;

    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: isLast
              ? BorderSide.none
              : BorderSide(
                  color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.15),
                  width: 1,
                ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: color.withValues(alpha: 0.3),
                  width: 1,
                ),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _getTypeLabel(payment.type),
                    style: Theme.of(context).textTheme.bodyMedium?.semiBold,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    DateFormat('dd/MM/yyyy').format(payment.date),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  cycle.currency == 'USD'
                      ? Formatters.usd(payment.amount.abs())
                      : Formatters.cup(payment.amount.abs()),
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMovementsSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          child: Column(
            children: cycle.movements.asMap().entries.map((entry) {
              final index = entry.key;
              final movement = entry.value;
              final isLast = index == cycle.movements.length - 1;
              return _buildMovementCard(context, movement, isLast);
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: BrandColors.blue.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: BrandColors.blue.withValues(alpha: 0.3), width: 1),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.history, color: BrandColors.blue, size: 20),
                  const SizedBox(width: 12),
                  Text(
                    'Total de movimientos',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
              Text(
                '${cycle.movementCount}',
                style: TextStyle(
                  color: BrandColors.blue,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMovementCard(BuildContext context, ClientLedgerEntry movement, bool isLast) {
    final isPositive = movement.amount > 0;
    final color = isPositive ? BrandColors.orange : BrandColors.blue;
    final icon = _getIconForType(movement.type);

    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: isLast
              ? BorderSide.none
              : BorderSide(
                  color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.15),
                  width: 1,
                ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: color.withValues(alpha: 0.3),
                  width: 1,
                ),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    movement.description,
                    style: Theme.of(context).textTheme.bodyMedium?.semiBold,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_getTypeLabel(movement.type)} • ${DateFormat('dd/MM/yyyy').format(movement.date)}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  cycle.currency == 'USD'
                      ? Formatters.usd(movement.amount.abs())
                      : Formatters.cup(movement.amount.abs()),
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getIconForType(ClientMovementType type) {
    switch (type) {
      case ClientMovementType.charge:
        return Icons.receipt;
      case ClientMovementType.paymentReceived:
        return Icons.payment;
      case ClientMovementType.creditGiven:
        return Icons.account_balance_wallet;
      case ClientMovementType.debitAdjustment:
        return Icons.add_circle;
      case ClientMovementType.creditAdjustment:
        return Icons.remove_circle;
      case ClientMovementType.refund:
        return Icons.undo;
      case ClientMovementType.balanceApplied:
        return Icons.account_balance;
      case ClientMovementType.openingBalance:
        return Icons.inventory;
    }
  }

  String _getTypeLabel(ClientMovementType type) {
    switch (type) {
      case ClientMovementType.charge:
        return 'Cargo';
      case ClientMovementType.paymentReceived:
        return 'Pago recibido';
      case ClientMovementType.creditGiven:
        return 'Saldo a favor';
      case ClientMovementType.debitAdjustment:
        return 'Ajuste débito';
      case ClientMovementType.creditAdjustment:
        return 'Ajuste crédito';
      case ClientMovementType.refund:
        return 'Devolución';
      case ClientMovementType.balanceApplied:
        return 'Aplicación de saldo';
      case ClientMovementType.openingBalance:
        return 'Balance inicial';
    }
  }

  void _exportCyclePdf(BuildContext context) async {
    try {
      final exportService = context.read<ExportService>();
      await exportService.showCyclePdfPreview(
        context: context,
        cycle: cycle,
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error al exportar PDF')),
        );
      }
    }
  }

  void _exportCycleImage(BuildContext context) async {
    try {
      final exportService = context.read<ExportService>();
      await exportService.showCycleImagePreview(
        context: context,
        cycle: cycle,
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error al exportar imagen')),
        );
      }
    }
  }

  void _closeManually(BuildContext context) async {
    final shouldClose = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Cerrar negocio'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Este negocio aún tiene saldo pendiente.'),
            const SizedBox(height: 12),
            const Text('¿Desea cerrarlo manualmente?'),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.info_outline, color: Colors.orange.shade700, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'Saldo al cierre:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.orange.shade900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    cycle.currency == 'USD' 
                      ? Formatters.usd(cycle.netBalance) 
                      : Formatters.cup(cycle.netBalance),
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.orange.shade900,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'El saldo restante no será modificado y quedará registrado en el historial del negocio.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Cerrar negocio'),
          ),
        ],
      ),
    );

    if (shouldClose == true) {
      try {
        final cycleService = context.read<AccountCycleService>();
        await cycleService.closeManually(cycle);
        
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Negocio cerrado manualmente'),
              backgroundColor: BrandColors.green,
            ),
          );
          context.pop(true); // Retorna true para indicar que se cerró manualmente
        }
      } catch (e) {
        debugPrint('Error al cerrar negocio manualmente: $e');
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error al cerrar el negocio: ${e.toString()}'),
              backgroundColor: BrandColors.red,
            ),
          );
        }
      }
    }
  }
}
