import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:pago_de_facturas/models/client.dart';
import 'package:pago_de_facturas/models/client_ledger_entry.dart';
import 'package:pago_de_facturas/services/client_service.dart';
import 'package:pago_de_facturas/services/client_ledger_service.dart';
import 'package:pago_de_facturas/services/account_cycle_service.dart';
import 'package:pago_de_facturas/theme.dart';
import 'package:pago_de_facturas/utils/formatting.dart';
import 'package:pago_de_facturas/widgets/app_top_bar.dart';

/// Página para registrar abonos al negocio abierto del cliente
/// Los abonos ya no se asocian a una tabla específica, sino al negocio completo
class ClientAbonoPage extends StatefulWidget {
  final String clientId;

  const ClientAbonoPage({super.key, required this.clientId});

  @override
  State<ClientAbonoPage> createState() => _ClientAbonoPageState();
}

class _ClientAbonoPageState extends State<ClientAbonoPage> {
  ClientModel? _client;
  bool _loading = true;
  String _selectedCurrency = 'USD';
  double _usdBalance = 0.0;
  double _cupBalance = 0.0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final clientService = context.read<ClientService>();
      final cycleService = context.read<AccountCycleService>();
      
      final client = await clientService.findById(widget.clientId);
      if (client == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Cliente no encontrado')),
          );
          context.pop();
        }
        return;
      }

      final usdBalance = await cycleService.getActiveBalance(widget.clientId, 'USD');
      final cupBalance = await cycleService.getActiveBalance(widget.clientId, 'CUP');

      setState(() {
        _client = client;
        _usdBalance = usdBalance;
        _cupBalance = cupBalance;
        _loading = false;
      });
    } catch (e) {
      debugPrint('Error loading client data: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error al cargar datos del cliente')),
        );
        context.pop();
      }
    }
  }

  Future<void> _registerAbono() async {
    final dateController = TextEditingController(
      text: DateFormat('dd/MM/yyyy').format(DateTime.now()),
    );
    final amountController = TextEditingController();
    DateTime selectedDate = DateTime.now();
    String selectedCurrency = _selectedCurrency;

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Registrar abono al negocio'),
        content: StatefulBuilder(
          builder: (context, setDialogState) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Selector de moneda
              const Text('Moneda:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'USD', label: Text('USD')),
                  ButtonSegment(value: 'CUP', label: Text('CUP')),
                ],
                selected: {selectedCurrency},
                onSelectionChanged: (Set<String> newSelection) {
                  setDialogState(() {
                    selectedCurrency = newSelection.first;
                  });
                },
              ),
              const SizedBox(height: 16),
              
              // Campo de fecha
              TextField(
                controller: dateController,
                decoration: const InputDecoration(
                  labelText: 'Fecha',
                  hintText: 'dd/mm/aaaa',
                  prefixIcon: Icon(Icons.calendar_today),
                ),
                readOnly: true,
                onTap: () async {
                  final picked = await showDatePicker(
                    context: dialogContext,
                    initialDate: selectedDate,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) {
                    setDialogState(() {
                      selectedDate = picked;
                      dateController.text = DateFormat('dd/MM/yyyy').format(picked);
                    });
                  }
                },
              ),
              const SizedBox(height: 16),
              
              // Campo de monto
              TextField(
                controller: amountController,
                decoration: InputDecoration(
                  labelText: 'Monto del abono',
                  prefixText: selectedCurrency == 'USD' ? '\$ ' : '\$ ',
                  prefixIcon: const Icon(Icons.payment),
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                autofocus: true,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Registrar'),
          ),
        ],
      ),
    );

    if (result != true || !mounted) return;

    final amount = double.tryParse(amountController.text.trim());
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresa un monto válido mayor que cero')),
      );
      return;
    }

    try {
      final ledgerService = context.read<ClientLedgerService>();
      
      await ledgerService.addMovement(
        clientId: widget.clientId,
        date: selectedDate,
        amount: -amount, // Negativo = pago recibido, disminuye deuda
        currency: selectedCurrency,
        type: ClientMovementType.paymentReceived,
        description: 'Abono recibido al negocio',
      );

      if (!mounted) return;
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Abono de ${selectedCurrency == 'USD' ? Formatters.usd(amount) : Formatters.cup(amount)} registrado'),
          backgroundColor: BrandColors.green,
        ),
      );
      
      context.pop(true);
    } catch (e) {
      debugPrint('Error registering abono: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Error al registrar el abono'),
          backgroundColor: BrandColors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _client == null) {
      return Scaffold(
        appBar: const AppTopBar(title: 'Registrar abono', showBack: true),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final hasUsdBalance = _usdBalance.abs() > 0.001;
    final hasCupBalance = _cupBalance.abs() > 0.001;
    final hasAnyBalance = hasUsdBalance || hasCupBalance;

    return Scaffold(
      appBar: const AppTopBar(title: 'Registrar abono', showBack: true),
      body: hasAnyBalance
          ? _buildAbonoForm()
          : _buildNoBalanceState(),
    );
  }

  Widget _buildNoBalanceState() {
    return Center(
      child: Padding(
        padding: AppSpacing.paddingXl,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.check_circle_outline,
              size: 80,
              color: BrandColors.green,
            ),
            const SizedBox(height: 16),
            Text(
              'Sin negocio abierto',
              style: context.textStyles.titleLarge?.bold,
            ),
            const SizedBox(height: 8),
            Text(
              '${_client!.fullName} no tiene negocios abiertos en este momento',
              style: context.textStyles.bodyMedium?.withColor(BrandColors.gray500),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () => context.pop(),
              icon: const Icon(Icons.arrow_back),
              label: const Text('Volver'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAbonoForm() {
    final hasUsdBalance = _usdBalance.abs() > 0.001;
    final hasCupBalance = _cupBalance.abs() > 0.001;

    return SingleChildScrollView(
      padding: AppSpacing.paddingLg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Información del cliente
          Card(
            child: Padding(
              padding: AppSpacing.paddingLg,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [BrandColors.blue, BrandColors.blueLight],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          child: Text(
                            _client!.fullName.isNotEmpty ? _client!.fullName[0].toUpperCase() : '?',
                            style: context.textStyles.headlineSmall?.bold.withColor(Colors.white),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _client!.fullName,
                              style: context.textStyles.titleLarge?.bold,
                            ),
                            if (_client!.shortName.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                _client!.shortName,
                                style: context.textStyles.bodyMedium?.withColor(BrandColors.gray500),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Saldos del negocio abierto
          Card(
            child: Padding(
              padding: AppSpacing.paddingLg,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.account_balance_wallet, color: BrandColors.orange, size: 24),
                      const SizedBox(width: 12),
                      Text(
                        'Saldo del negocio abierto',
                        style: context.textStyles.titleMedium?.bold,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  
                  if (hasUsdBalance)
                    _buildBalanceRow(
                      label: 'USD',
                      amount: _usdBalance,
                      currency: 'USD',
                    ),
                  
                  if (hasUsdBalance && hasCupBalance)
                    const Divider(height: 24),
                  
                  if (hasCupBalance)
                    _buildBalanceRow(
                      label: 'CUP',
                      amount: _cupBalance,
                      currency: 'CUP',
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Información sobre abonos
          Container(
            padding: AppSpacing.paddingMd,
            decoration: BoxDecoration(
              color: BrandColors.blue.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: BrandColors.blue.withValues(alpha: 0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: BrandColors.blue, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sobre los abonos',
                        style: context.textStyles.titleSmall?.bold.withColor(BrandColors.blue),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Los abonos se aplican al negocio abierto completo, no a tablas individuales. Si el abono supera el saldo de una tabla, el sobrante se aplicará automáticamente al resto del negocio.',
                        style: context.textStyles.bodySmall?.withColor(BrandColors.gray700),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          // Botón para registrar abono
          FilledButton.icon(
            onPressed: _registerAbono,
            icon: const Icon(Icons.payment),
            label: const Text('Registrar abono'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBalanceRow({
    required String label,
    required double amount,
    required String currency,
  }) {
    final isPositive = amount > 0;
    final color = isPositive ? BrandColors.orange : BrandColors.green;
    final icon = isPositive ? Icons.arrow_upward : Icons.arrow_downward;
    final statusText = isPositive ? 'Cliente debe' : 'Saldo a favor';

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: context.textStyles.labelLarge?.bold.withColor(BrandColors.gray600),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(icon, size: 14, color: color),
                const SizedBox(width: 4),
                Text(
                  statusText,
                  style: context.textStyles.bodySmall?.withColor(BrandColors.gray500),
                ),
              ],
            ),
          ],
        ),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              currency == 'USD' ? Formatters.usd(amount.abs()) : Formatters.cup(amount.abs()),
              textAlign: TextAlign.right,
              style: context.textStyles.headlineSmall?.bold.withColor(color),
            ),
          ),
        ),
      ],
    );
  }
}
