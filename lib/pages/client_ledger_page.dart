import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:pago_de_facturas/models/client.dart';
import 'package:pago_de_facturas/models/client_ledger_entry.dart';
import 'package:pago_de_facturas/services/client_ledger_service.dart';
import 'package:pago_de_facturas/services/client_service.dart';
import 'package:pago_de_facturas/services/account_cycle_service.dart';
import 'package:pago_de_facturas/theme.dart';
import 'package:pago_de_facturas/utils/formatting.dart';
import 'package:pago_de_facturas/widgets/app_top_bar.dart';
import 'package:pago_de_facturas/nav.dart';

class ClientLedgerPage extends StatefulWidget {
  final String clientId;

  const ClientLedgerPage({super.key, required this.clientId});

  @override
  State<ClientLedgerPage> createState() => _ClientLedgerPageState();
}

class _ClientLedgerPageState extends State<ClientLedgerPage> {
  ClientModel? _client;
  bool _loading = true;
  String _filterCurrency = 'ALL'; // ALL, USD, CUP

  @override
  void initState() {
    super.initState();
    _loadClient();
  }

  Future<void> _loadClient() async {
    final clientService = context.read<ClientService>();
    final clients = await clientService.getAll();
    _client = clients.firstWhere(
      (c) => c.id == widget.clientId,
      orElse: () => throw Exception('Client not found'),
    );
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _client == null) {
      return Scaffold(
        appBar: const AppTopBar(title: 'Cuenta Corriente', showBack: true),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final ledgerService = context.watch<ClientLedgerService>();

    // Calcular datos con manejo de errores
    List<ClientLedgerEntry> movements = [];
    double usdBalance = 0.0;
    double cupBalance = 0.0;
    ClientLedgerTotals usdTotals = const ClientLedgerTotals(
      charges: 0.0,
      paymentsReceived: 0.0,
      creditsGiven: 0.0,
      adjustments: 0.0,
      balance: 0.0,
    );
    ClientLedgerTotals cupTotals = const ClientLedgerTotals(
      charges: 0.0,
      paymentsReceived: 0.0,
      creditsGiven: 0.0,
      adjustments: 0.0,
      balance: 0.0,
    );

    try {
      movements = _filterCurrency == 'ALL'
          ? ledgerService.getMovementsByClient(widget.clientId)
          : ledgerService.getClientMovementsByCurrency(widget.clientId, _filterCurrency);

      usdBalance = ledgerService.getClientBalance(widget.clientId, currency: 'USD');
      cupBalance = ledgerService.getClientBalance(widget.clientId, currency: 'CUP');
      
      usdTotals = ledgerService.getClientTotals(widget.clientId, currency: 'USD');
      cupTotals = ledgerService.getClientTotals(widget.clientId, currency: 'CUP');
    } catch (e) {
    }

    final cycleService = context.watch<AccountCycleService>();
    
    return Scaffold(
      appBar: AppTopBar(
        title: 'Cuenta - ${_client!.shortName.isNotEmpty ? _client!.shortName : _client!.fullName}',
        showBack: true,
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              if (value == 'edit') {
                context.push('${AppRoutes.clientForm}?id=${widget.clientId}');
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Icons.edit, size: 20),
                    SizedBox(width: 8),
                    Text('Editar cliente'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddMovementDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo movimiento'),
      ),
      body: ListView(
        padding: AppSpacing.paddingLg,
        children: [
          // BLOQUE RESUMEN FINANCIERO (3 CARDS)
          _buildFinancialSummary(cycleService),
          const SizedBox(height: 24),
          
          Divider(
            height: 1,
            thickness: 1,
            color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 24),
          
          // TOTALES USD
          if (usdTotals.charges != 0 || usdTotals.paymentsReceived != 0 || usdTotals.creditsGiven != 0)
            _buildTotalsCard('USD', usdTotals),
          
          // TOTALES CUP
          if (cupTotals.charges != 0 || cupTotals.paymentsReceived != 0 || cupTotals.creditsGiven != 0)
            _buildTotalsCard('CUP', cupTotals),

          const SizedBox(height: 16),

          // FILTRO DE MONEDA
          _buildCurrencyFilter(),

          const SizedBox(height: 12),

          // LISTA DE MOVIMIENTOS
          if (movements.isEmpty) _buildEmptyState(),
          if (movements.isNotEmpty) ...[
            Text(
              'Movimientos (${movements.length})',
              style: Theme.of(context).textTheme.titleMedium?.semiBold,
            ),
            const SizedBox(height: 8),
            ...movements.map((movement) => _buildMovementCard(movement)),
          ],

          const SizedBox(height: 80), // Espacio para FAB
        ],
      ),
    );
  }

  /// Construye el bloque de resumen financiero con 3 cards:
  /// 1. Negocio Activo
  /// 2. Saldo Residual
  /// 3. Total Cliente
  Widget _buildFinancialSummary(AccountCycleService cycleService) {
    return FutureBuilder<Map<String, Map<String, double>>>(
      future: _loadFinancialData(cycleService),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        
        final data = snapshot.data!;
        final usdActive = data['USD']!['active']!;
        final usdResidual = data['USD']!['residual']!;
        final usdTotal = usdActive + usdResidual;
        
        final cupActive = data['CUP']!['active']!;
        final cupResidual = data['CUP']!['residual']!;
        final cupTotal = cupActive + cupResidual;
        
        return LayoutBuilder(
          builder: (context, constraints) {
            // Determinar cuántas cards por fila según el ancho disponible
            final screenWidth = constraints.maxWidth;
            final cardsPerRow = screenWidth < 500 ? 1 : (screenWidth < 800 ? 2 : 3);
            final cardWidth = screenWidth < 500 
                ? screenWidth 
                : (screenWidth < 800 
                    ? (screenWidth - 12) / 2 
                    : (screenWidth - 24) / 3);
            
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                // CARD 1: NEGOCIO ACTIVO
                SizedBox(
                  width: cardsPerRow == 1 ? screenWidth : cardWidth,
                  child: _buildSummaryCard(
                    title: 'ACTIVO',
                    icon: Icons.account_balance_wallet,
                    usdAmount: usdActive,
                    cupAmount: cupActive,
                    color: _getActiveColor(usdActive, cupActive),
                    badge: _getActiveBadge(usdActive, cupActive),
                  ),
                ),
                
                // CARD 2: SALDO RESIDUAL
                SizedBox(
                  width: cardsPerRow == 1 ? screenWidth : cardWidth,
                  child: _buildSummaryCard(
                    title: 'RESIDUAL',
                    icon: Icons.history,
                    usdAmount: usdResidual,
                    cupAmount: cupResidual,
                    color: BrandColors.gray600,
                    badge: null,
                  ),
                ),
                
                // CARD 3: BALANCE TOTAL
                SizedBox(
                  width: cardsPerRow == 1 ? screenWidth : cardWidth,
                  child: _buildSummaryCard(
                    title: 'TOTAL',
                    icon: Icons.analytics,
                    usdAmount: usdTotal,
                    cupAmount: cupTotal,
                    color: _getTotalColor(usdTotal, cupTotal),
                    badge: null,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
  
  /// Carga datos financieros del cliente (activo, residual)
  Future<Map<String, Map<String, double>>> _loadFinancialData(AccountCycleService cycleService) async {
    final usdActive = await cycleService.getActiveBalance(widget.clientId, 'USD');
    final usdResidual = await cycleService.getResidualBalance(widget.clientId, 'USD');
    
    final cupActive = await cycleService.getActiveBalance(widget.clientId, 'CUP');
    final cupResidual = await cycleService.getResidualBalance(widget.clientId, 'CUP');
    
    return {
      'USD': {'active': usdActive, 'residual': usdResidual},
      'CUP': {'active': cupActive, 'residual': cupResidual},
    };
  }
  
  /// Construye una card de resumen individual
  Widget _buildSummaryCard({
    required String title,
    required IconData icon,
    required double usdAmount,
    required double cupAmount,
    required Color color,
    required Widget? badge,
  }) {
    final showUsd = usdAmount.abs() >= 0.01;
    final showCup = cupAmount.abs() >= 0.01;
    
    return Card(
      elevation: 2,
      shadowColor: Colors.black.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              color.withValues(alpha: 0.08),
              color.withValues(alpha: 0.02),
            ],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Icono + Badge
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                if (badge != null) ...[
                  const Spacer(),
                  badge,
                ],
              ],
            ),
            const SizedBox(height: 16),
            
            // Título
            Text(
              title,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 12,
                letterSpacing: 1.0,
              ),
            ),
            const SizedBox(height: 20),
            
            // Montos con indicador de moneda - SIEMPRE EN UNA LÍNEA
            if (!showUsd && !showCup)
              Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '\$0.00',
                        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          color: BrandColors.green,
                          fontWeight: FontWeight.bold,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            
            if (showUsd)
              Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        children: [
                          Text(
                            Formatters.usd(usdAmount),
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                              color: _getAmountColor(usdAmount),
                              fontWeight: FontWeight.bold,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: BrandColors.blue.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'USD',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: BrandColors.blue,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            
            if (showCup) ...[
              if (showUsd) const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        children: [
                          Text(
                            Formatters.cup(cupAmount),
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: _getAmountColor(cupAmount),
                              fontWeight: FontWeight.bold,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: BrandColors.green.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'CUP',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: BrandColors.green,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
  
  /// Obtiene el color para negocio activo
  Color _getActiveColor(double usdAmount, double cupAmount) {
    final hasBalance = usdAmount.abs() >= 0.01 || cupAmount.abs() >= 0.01;
    return hasBalance ? BrandColors.orange : BrandColors.green;
  }
  
  /// Obtiene el badge para negocio activo
  Widget? _getActiveBadge(double usdAmount, double cupAmount) {
    final hasBalance = usdAmount.abs() >= 0.01 || cupAmount.abs() >= 0.01;
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: hasBalance 
          ? BrandColors.orange.withValues(alpha: 0.15) 
          : BrandColors.green.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: hasBalance 
            ? BrandColors.orange.withValues(alpha: 0.4) 
            : BrandColors.green.withValues(alpha: 0.4),
        ),
      ),
      child: Text(
        hasBalance ? 'ABIERTO' : 'CERRADO',
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.bold,
          color: hasBalance ? BrandColors.orange : BrandColors.green,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
  
  /// Obtiene el color para el total del cliente
  /// IMPORTANTE: NO mezcla monedas. Usa la moneda predominante.
  Color _getTotalColor(double usdAmount, double cupAmount) {
    // Si ambos son cercanos a 0, verde
    if (usdAmount.abs() < 0.01 && cupAmount.abs() < 0.01) {
      return BrandColors.green;
    }
    
    // Determinar moneda predominante (USD tiene prioridad si existe)
    final useUsd = usdAmount.abs() >= 0.01;
    final amount = useUsd ? usdAmount : cupAmount;
    
    // Color basado en la moneda activa
    if (amount.abs() < 0.01) return BrandColors.green;
    if (amount > 0) return BrandColors.orange; // Cliente debe
    return BrandColors.blue; // Empresa debe
  }
  
  /// Obtiene el color para un monto individual
  Color _getAmountColor(double amount) {
    if (amount.abs() < 0.01) return BrandColors.green;
    if (amount > 0) return BrandColors.orange;
    return BrandColors.blue;
  }

  Widget _buildTotalsCard(String currency, ClientLedgerTotals totals) {
    final currencyColor = currency == 'USD' ? BrandColors.blue : BrandColors.green;
    
    return Card(
      child: Padding(
        padding: AppSpacing.paddingMd,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: currencyColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Totales $currency',
                    style: Theme.of(context).textTheme.titleSmall?.semiBold.copyWith(
                      color: currencyColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildTotalRow('Total a cobrar:', totals.charges, currency, BrandColors.orange),
            _buildTotalRow('Total abonado:', totals.paymentsReceived, currency, BrandColors.green),
            if (totals.creditsGiven > 0)
              _buildTotalRow('Saldo a favor:', totals.creditsGiven, currency, BrandColors.blue),
          ],
        ),
      ),
    );
  }

  Widget _buildTotalRow(String label, double amount, String currency, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            flex: 3,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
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
                style: Theme.of(context).textTheme.bodyLarge?.bold.copyWith(
                  color: color,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrencyFilter() {
    return SegmentedButton<String>(
      segments: const [
        ButtonSegment(value: 'ALL', label: Text('Todas')),
        ButtonSegment(value: 'USD', label: Text('USD')),
        ButtonSegment(value: 'CUP', label: Text('CUP')),
      ],
      selected: {_filterCurrency},
      onSelectionChanged: (Set<String> newSelection) {
        setState(() => _filterCurrency = newSelection.first);
      },
    );
  }

  Widget _buildEmptyState() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: Column(
          children: [
            Icon(Icons.receipt_long, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'Sin movimientos',
              style: Theme.of(context).textTheme.titleMedium?.semiBold,
            ),
            const SizedBox(height: 8),
            Text(
              'Aún no hay movimientos registrados para este cliente',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMovementCard(ClientLedgerEntry movement) {
    final isPositive = movement.amount > 0;
    final color = isPositive ? BrandColors.orange : BrandColors.blue;
    final icon = _getIconForType(movement.type);
    
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () => _showMovementDetails(movement),
        onLongPress: () => _showDeleteMovementDialog(movement),
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: AppSpacing.paddingMd,
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: color.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 12),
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
                    Row(
                      children: [
                        Text(
                          _getTypeLabel(movement.type),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          ' • ${DateFormat('dd/MM/yyyy').format(movement.date)}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    movement.currency == 'USD'
                        ? Formatters.usd(movement.amount.abs())
                        : Formatters.cup(movement.amount.abs()),
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    textAlign: TextAlign.right,
                    style: Theme.of(context).textTheme.titleMedium?.bold.copyWith(
                      color: color,
                      letterSpacing: -0.3,
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      isPositive ? 'Cliente debe' : 'Tú debes',
                      softWrap: false,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: color,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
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
        return 'Ajuste a tu favor';
      case ClientMovementType.creditAdjustment:
        return 'Ajuste a favor del cliente';
      case ClientMovementType.refund:
        return 'Devolución';
      case ClientMovementType.balanceApplied:
        return 'Aplicación de saldo';
      case ClientMovementType.openingBalance:
        return 'Balance inicial';
    }
  }

  void _showMovementDetails(ClientLedgerEntry movement) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: AppSpacing.paddingLg,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Detalles del movimiento', style: Theme.of(context).textTheme.titleLarge?.bold),
            const SizedBox(height: 16),
            _buildDetailRow('Tipo:', _getTypeLabel(movement.type)),
            _buildDetailRow('Fecha:', DateFormat('dd/MM/yyyy HH:mm').format(movement.date)),
            _buildDetailRow('Monto:', '${movement.currency} ${movement.amount.abs()}'),
            _buildDetailRow('Descripción:', movement.description),
            if (movement.relatedTableId != null && movement.type == ClientMovementType.charge)
              _buildDetailRow('Tabla:', movement.relatedTableId!),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: Theme.of(context).textTheme.bodyMedium?.semiBold),
          ),
          Expanded(
            child: Text(value, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddMovementDialog() async {
    String? selectedType;
    String selectedCurrency = 'USD';
    final amountCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    DateTime selectedDate = DateTime.now();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Nuevo movimiento', style: Theme.of(context).textTheme.titleLarge?.bold),
                const SizedBox(height: 16),
                
                // Tipo de movimiento
                DropdownButtonFormField<String>(
                  value: selectedType,
                  decoration: const InputDecoration(labelText: 'Tipo de movimiento'),
                  items: const [
                    DropdownMenuItem(value: 'payment', child: Text('Pago recibido')),
                    DropdownMenuItem(value: 'credit', child: Text('Saldo a favor del cliente')),
                    DropdownMenuItem(value: 'debit_adj', child: Text('Ajuste a tu favor')),
                    DropdownMenuItem(value: 'credit_adj', child: Text('Ajuste a favor del cliente')),
                    DropdownMenuItem(value: 'refund', child: Text('Devolución')),
                    DropdownMenuItem(value: 'charge', child: Text('Cargo manual')),
                  ],
                  onChanged: (v) => setModalState(() => selectedType = v),
                ),
                const SizedBox(height: 12),
                
                // Moneda
                DropdownButtonFormField<String>(
                  value: selectedCurrency,
                  decoration: const InputDecoration(labelText: 'Moneda'),
                  items: const [
                    DropdownMenuItem(value: 'USD', child: Text('USD')),
                    DropdownMenuItem(value: 'CUP', child: Text('CUP')),
                  ],
                  onChanged: (v) => setModalState(() => selectedCurrency = v!),
                ),
                const SizedBox(height: 12),
                
                // Monto
                TextField(
                  controller: amountCtrl,
                  decoration: const InputDecoration(labelText: 'Monto'),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                ),
                const SizedBox(height: 12),
                
                // Descripción
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(labelText: 'Descripción'),
                  maxLines: 2,
                ),
                const SizedBox(height: 12),
                
                // Fecha
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Fecha'),
                  subtitle: Text(DateFormat('dd/MM/yyyy').format(selectedDate)),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: selectedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) {
                      setModalState(() => selectedDate = picked);
                    }
                  },
                ),
                const SizedBox(height: 16),
                
                // Botón guardar
                FilledButton.icon(
                  onPressed: () async {
                    if (selectedType == null || amountCtrl.text.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Completa todos los campos')),
                      );
                      return;
                    }

                    final amount = double.tryParse(amountCtrl.text.replaceAll(',', '.'));
                    if (amount == null || amount <= 0) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Monto inválido')),
                      );
                      return;
                    }

                    ClientMovementType type;
                    double signedAmount;

                    switch (selectedType) {
                      case 'payment':
                        type = ClientMovementType.paymentReceived;
                        signedAmount = -amount; // Negativo
                        break;
                      case 'credit':
                        type = ClientMovementType.creditGiven;
                        signedAmount = -amount; // Negativo
                        break;
                      case 'debit_adj':
                        type = ClientMovementType.debitAdjustment;
                        signedAmount = amount; // Positivo
                        break;
                      case 'credit_adj':
                        type = ClientMovementType.creditAdjustment;
                        signedAmount = -amount; // Negativo
                        break;
                      case 'refund':
                        type = ClientMovementType.refund;
                        signedAmount = -amount; // Negativo
                        break;
                      case 'charge':
                        type = ClientMovementType.charge;
                        signedAmount = amount; // Positivo
                        break;
                      default:
                        return;
                    }

                    final ledgerService = context.read<ClientLedgerService>();
                    await ledgerService.addMovement(
                      clientId: widget.clientId,
                      date: selectedDate,
                      amount: signedAmount,
                      currency: selectedCurrency,
                      type: type,
                      description: descCtrl.text.isEmpty ? _getTypeLabel(type) : descCtrl.text,
                    );

                    if (context.mounted) {
                      context.pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Movimiento agregado')),
                      );
                    }
                  },
                  icon: const Icon(Icons.save),
                  label: const Text('Guardar'),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showDeleteMovementDialog(ClientLedgerEntry movement) async {
    // Solo permitir eliminar movimientos manuales
    // No permitir eliminar:
    // 1. Movimientos migrados automáticamente
    // 2. Cargos generados por tablas (deben eliminarse eliminando la tabla desde Historial)
    // 3. Pagos aplicados internamente (gestionar desde abonos del negocio)
    
    if (movement.description.contains('migrado')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pueden eliminar movimientos migrados automáticamente')),
      );
      return;
    }
    
    if (movement.relatedTableId != null && movement.type == ClientMovementType.charge) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Para eliminar este cargo, elimina la tabla desde el Historial')),
      );
      return;
    }
    
    if (movement.relatedTableId != null && movement.type == ClientMovementType.paymentReceived) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Este pago fue aplicado automáticamente. Para gestionar abonos, registra nuevos pagos desde el negocio del cliente')),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar movimiento'),
        content: const Text('¿Seguro que deseas eliminar este movimiento? Esta acción no se puede deshacer.'),
        actions: [
          TextButton(
            onPressed: () => context.pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => context.pop(true),
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await context.read<ClientLedgerService>().deleteMovement(movement.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Movimiento eliminado')),
        );
      }
    }
  }
}
