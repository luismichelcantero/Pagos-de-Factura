import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:pago_de_facturas/models/client.dart';
import 'package:pago_de_facturas/models/account_cycle.dart';
import 'package:pago_de_facturas/models/client_ledger_entry.dart';
import 'package:pago_de_facturas/services/account_cycle_service.dart';
import 'package:pago_de_facturas/services/client_service.dart';
import 'package:pago_de_facturas/services/export_service.dart';
import 'package:pago_de_facturas/theme.dart';
import 'package:pago_de_facturas/utils/formatting.dart';
import 'package:pago_de_facturas/widgets/app_top_bar.dart';
import 'package:pago_de_facturas/pages/account_cycle_detail_page.dart';

/// Estados de Cuenta por Ciclos - Nueva capa documental
/// 
/// Esta pantalla muestra estados de cuenta basados en CICLOS completos,
/// no solo en tablas individuales.
/// 
/// Un ciclo representa un expediente completo de un período contable
/// que se abre cuando el balance pasa de 0 a != 0 y se cierra cuando vuelve a 0.
/// 
/// Cada ciclo puede incluir:
/// - Una o varias tablas
/// - Anticipos sin tabla
/// - Ajustes y devoluciones
/// - Todo mezclado en el ledger
class AccountManagementPage extends StatefulWidget {
  final String? clientId;

  const AccountManagementPage({super.key, this.clientId});

  @override
  State<AccountManagementPage> createState() => _AccountManagementPageState();
}

class _AccountManagementPageState extends State<AccountManagementPage> {
  bool _isLoading = true;
  ClientModel? _client;
  List<AccountCycle> _usdCycles = [];
  List<AccountCycle> _cupCycles = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  Future<void> _loadData() async {
    if (!mounted) return;

    setState(() => _isLoading = true);

    try {
      if (widget.clientId != null) {
        final clientService = context.read<ClientService>();
        final clients = await clientService.getAll();
        _client = clients.firstWhere(
          (c) => c.id == widget.clientId,
          orElse: () => throw Exception('Cliente no encontrado'),
        );

        // Cargar ciclos del cliente con manejo robusto
        final cycleService = context.read<AccountCycleService>();
        final clientName = _client!.shortName.isNotEmpty ? _client!.shortName : _client!.fullName;
        
        try {
          _usdCycles = await cycleService.getCyclesForClient(_client!.id, clientName, 'USD');
        } catch (e) {
          _usdCycles = [];
        }
        
        try {
          _cupCycles = await cycleService.getCyclesForClient(_client!.id, clientName, 'CUP');
        } catch (e) {
          _cupCycles = [];
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al cargar datos del cliente'),
            action: SnackBarAction(
              label: 'Reintentar',
              onPressed: _loadData,
            ),
          ),
        );
      }
    } finally {
      // SIEMPRE resetear estado de carga
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    String title = 'Estados de Cuenta';
    if (_client != null) {
      title = 'Estados de Cuenta - ${_client!.shortName.isNotEmpty ? _client!.shortName : _client!.fullName}';
    }

    if (_isLoading) {
      return Scaffold(
        appBar: AppTopBar(title: title, showBack: true),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_client == null) {
      return _buildAllClientsView(title);
    }

    return _buildClientCyclesView(title);
  }

  Widget _buildAllClientsView(String title) {
    return Scaffold(
      appBar: AppTopBar(title: title, showBack: true),
      body: FutureBuilder<List<ClientModel>>(
        future: context.read<ClientService>().getAll(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return _buildErrorState('Error al cargar clientes', snapshot.error.toString(), () {
              setState(() {}); // Trigger rebuild
            });
          }

          if (!snapshot.hasData) {
            return _buildEmptyState();
          }

          final clients = snapshot.data!;

          return FutureBuilder<Map<String, Map<String, List<AccountCycle>>>>(
            future: context.read<AccountCycleService>().getAllCycles(),
            builder: (context, cyclesSnapshot) {
              if (cyclesSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (cyclesSnapshot.hasError) {
                return _buildErrorState('Error al cargar ciclos', cyclesSnapshot.error.toString(), () {
                  setState(() {}); // Trigger rebuild
                });
              }

              if (!cyclesSnapshot.hasData) {
                return _buildEmptyState();
              }

              final allCycles = cyclesSnapshot.data!;

              // Filtrar clientes que tienen ciclos
              final clientsWithCycles = clients.where((client) {
                final cycles = allCycles[client.id];
                if (cycles == null) return false;
                final usdCycles = cycles['USD'] ?? [];
                final cupCycles = cycles['CUP'] ?? [];
                return usdCycles.isNotEmpty || cupCycles.isNotEmpty;
              }).toList();

              if (clientsWithCycles.isEmpty) {
                return _buildEmptyState();
              }

              return ListView.builder(
                padding: AppSpacing.paddingLg,
                itemCount: clientsWithCycles.length,
                itemBuilder: (context, index) {
                  final client = clientsWithCycles[index];
                  final cycles = allCycles[client.id]!;
                  return _buildClientSummaryCard(client, cycles);
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildClientCyclesView(String title) {
    final allCycles = [..._usdCycles, ..._cupCycles];
    final openCycles = allCycles.where((c) => c.isOpen).toList();
    final closedCycles = allCycles.where((c) => c.isClosed).toList();

    // Calcular saldo total pendiente (solo ciclos abiertos)
    final totalPendingBalance = openCycles.fold<double>(0.0, (sum, cycle) => sum + cycle.netBalance);

    return Scaffold(
      appBar: AppTopBar(title: title, showBack: true),
      body: allCycles.isEmpty
          ? _buildEmptyState()
          : ListView(
              padding: AppSpacing.paddingLg,
              children: [
                // Header con contador
                Card(
                  color: Colors.grey.shade900,
                  child: Padding(
                    padding: AppSpacing.paddingMd,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Estados de Cuenta',
                          style: Theme.of(context).textTheme.headlineSmall?.bold.copyWith(color: Colors.white),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Negocios Abiertos: ${openCycles.length} | Negocios Cerrados: ${closedCycles.length}',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey.shade300),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                
                // Estados Abiertos
                if (openCycles.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 12),
                    child: Row(
                      children: [
                        Container(
                          width: 4,
                          height: 24,
                          decoration: BoxDecoration(
                            color: const Color(0xFF1976D2),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Negocios Abiertos',
                          style: Theme.of(context).textTheme.titleLarge?.bold.copyWith(color: const Color(0xFF1976D2)),
                        ),
                      ],
                    ),
                  ),
                  ...openCycles.map((cycle) => _buildCycleCard(context, cycle)),
                  const SizedBox(height: 16),
                  
                  // Saldo Total Pendiente (solo si hay balance)
                  if (totalPendingBalance.abs() > 0.0001)
                    Card(
                      color: totalPendingBalance > 0 ? const Color(0xFFFFF3E0) : const Color(0xFFE3F2FD),
                      child: Padding(
                        padding: AppSpacing.paddingMd,
                        child: Column(
                          children: [
                            Text(
                              totalPendingBalance > 0 ? 'SALDO PENDIENTE' : 'DEUDA PENDIENTE',
                              style: Theme.of(context).textTheme.titleSmall?.bold.copyWith(
                                color: totalPendingBalance > 0 ? const Color(0xFFE65100) : const Color(0xFF0277BD),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (openCycles.any((c) => c.currency == 'USD' && c.netBalance.abs() > 0.0001)) ...[
                                  Column(
                                    children: [
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          Formatters.usd(openCycles.where((c) => c.currency == 'USD').fold<double>(0.0, (sum, c) => sum + c.netBalance)),
                                          style: Theme.of(context).textTheme.headlineMedium?.bold.copyWith(
                                            color: totalPendingBalance > 0 ? const Color(0xFFE65100) : const Color(0xFF0277BD),
                                          ),
                                        ),
                                      ),
                                      Text('USD', style: Theme.of(context).textTheme.bodySmall),
                                    ],
                                  ),
                                  if (openCycles.any((c) => c.currency == 'CUP' && c.netBalance.abs() > 0.0001))
                                    const SizedBox(width: 24),
                                ],
                                if (openCycles.any((c) => c.currency == 'CUP' && c.netBalance.abs() > 0.0001))
                                  Column(
                                    children: [
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          Formatters.cup(openCycles.where((c) => c.currency == 'CUP').fold<double>(0.0, (sum, c) => sum + c.netBalance)),
                                          style: Theme.of(context).textTheme.headlineMedium?.bold.copyWith(
                                            color: totalPendingBalance > 0 ? const Color(0xFFE65100) : const Color(0xFF0277BD),
                                          ),
                                        ),
                                      ),
                                      Text('CUP', style: Theme.of(context).textTheme.bodySmall),
                                    ],
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 24),
                ],
                
                // Estados Cerrados
                if (closedCycles.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 12),
                    child: Row(
                      children: [
                        Container(
                          width: 4,
                          height: 24,
                          decoration: BoxDecoration(
                            color: const Color(0xFF388E3C),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Negocios Cerrados (Completados)',
                          style: Theme.of(context).textTheme.titleLarge?.bold.copyWith(color: const Color(0xFF388E3C)),
                        ),
                      ],
                    ),
                  ),
                  ...closedCycles.map((cycle) => _buildCycleCard(context, cycle)),
                ],
              ],
            ),
    );
  }

  Widget _buildClientSummaryCard(ClientModel client, Map<String, List<AccountCycle>> cycles) {
    final usdCycles = cycles['USD'] ?? [];
    final cupCycles = cycles['CUP'] ?? [];
    final hasOpenUsd = usdCycles.any((c) => c.isOpen);
    final hasOpenCup = cupCycles.any((c) => c.isOpen);

    return Card(
      elevation: 4,
      margin: const EdgeInsets.only(bottom: 16),
      color: const Color(0xFF1A2332),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFF37485A), width: 1),
      ),
      child: InkWell(
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AccountManagementPage(clientId: client.id),
            ),
          );
          // Refrescar después de regresar
          if (mounted) {
            setState(() {});
          }
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header con nombre del cliente
              Row(
                children: [
                  Container(
                    width: 4,
                    height: 24,
                    decoration: BoxDecoration(
                      color: const Color(0xFF5A9FD4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      client.shortName.isNotEmpty ? client.shortName : client.fullName,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: Color(0xFF7D8A9A), size: 28),
                ],
              ),
              const SizedBox(height: 20),
              
              // Contenido de monedas (dos paneles oscuros)
              Row(
                children: [
                  // USD Panel
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F1621),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF2A3544), width: 1),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Chip de moneda USD
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E3A5F),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'USD',
                              style: TextStyle(
                                color: Color(0xFF5A9FD4),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          // Badge de estado
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: hasOpenUsd 
                                ? const Color(0xFF3D2415).withValues(alpha: 0.6)
                                : const Color(0xFF1A3A2E).withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              hasOpenUsd ? 'ABIERTO' : 'CERRADO',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: hasOpenUsd ? const Color(0xFFFFB74D) : const Color(0xFF66BB6A),
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          // Cantidad de negocios
                          Text(
                            '${usdCycles.length} negocio(s)',
                            style: const TextStyle(
                              color: Color(0xFF8FA5B8),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  
                  // Divisor sutil
                  Container(
                    width: 1,
                    height: 80,
                    color: const Color(0xFF2A3544),
                    margin: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  
                  // CUP Panel
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F1621),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF2A3544), width: 1),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Chip de moneda CUP
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1A3D3A),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'CUP',
                              style: TextStyle(
                                color: Color(0xFF4DB6AC),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          // Badge de estado
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: hasOpenCup 
                                ? const Color(0xFF3D2415).withValues(alpha: 0.6)
                                : const Color(0xFF1A3A2E).withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              hasOpenCup ? 'ABIERTO' : 'CERRADO',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: hasOpenCup ? const Color(0xFFFFB74D) : const Color(0xFF66BB6A),
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          // Cantidad de negocios
                          Text(
                            '${cupCycles.length} negocio(s)',
                            style: const TextStyle(
                              color: Color(0xFF8FA5B8),
                              fontSize: 12,
                            ),
                          ),
                        ],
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

  Widget _buildCycleCard(BuildContext context, AccountCycle cycle) {
    final isOpen = cycle.isOpen;
    final totalApplied = cycle.totalPayments + cycle.totalBalanceApplied;
    final abonos = cycle.movements.where((m) => 
      m.type == ClientMovementType.paymentReceived || 
      m.type == ClientMovementType.balanceApplied
    ).length;

    // Determinar interpretación del saldo
    String balanceLabel;
    Color balanceColor;
    if (cycle.netBalance.abs() < 0.0001) {
      balanceLabel = 'SALDO LIQUIDADO';
      balanceColor = const Color(0xFF388E3C);
    } else if (cycle.netBalance > 0) {
      balanceLabel = 'SALDO PENDIENTE';
      balanceColor = const Color(0xFFE65100);
    } else {
      balanceLabel = 'DEUDA PENDIENTE';
      balanceColor = const Color(0xFF0277BD);
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: InkWell(
        onTap: () async {
          final result = await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (context) => AccountCycleDetailPage(cycle: cycle),
            ),
          );
          // Si se cerró manualmente, refrescar la lista
          if (result == true && mounted) {
            _loadData();
          }
        },
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Encabezado: Cliente + Badge Estado
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cycle.clientName,
                          style: Theme.of(context).textTheme.headlineSmall?.bold,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: cycle.currency == 'USD' ? Colors.blue : Colors.teal,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                cycle.currency,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: isOpen ? const Color(0xFF1976D2) : const Color(0xFF388E3C),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      isOpen ? 'ABIERTO' : 'CERRADO',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
              
              const SizedBox(height: 16),
              
              // Información de fechas
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Apertura: ${Formatters.date(cycle.openedAt)}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey.shade600),
                  ),
                  if (cycle.lastActivityDate != null && cycle.lastActivityDate != cycle.openedAt) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.access_time, size: 14, color: const Color(0xFF1976D2)),
                        const SizedBox(width: 6),
                        Text(
                          'Última actividad: ${Formatters.date(cycle.lastActivityDate!)}',
                          style: Theme.of(context).textTheme.bodyMedium?.semiBold.copyWith(color: const Color(0xFF1976D2)),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
              
              const SizedBox(height: 18),
              const Divider(height: 1),
              const SizedBox(height: 18),
              
              // Resumen en filas horizontales: TOTAL | APLICADO | SALDO
              Column(
                children: [
                  // TOTAL
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'TOTAL',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            cycle.currency == 'USD' ? Formatters.usd(cycle.totalCharges) : Formatters.cup(cycle.totalCharges),
                            style: Theme.of(context).textTheme.titleMedium?.bold,
                            textAlign: TextAlign.right,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  
                  // APLICADO
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'APLICADO',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            cycle.currency == 'USD' ? Formatters.usd(totalApplied) : Formatters.cup(totalApplied),
                            style: Theme.of(context).textTheme.titleMedium?.bold.copyWith(color: const Color(0xFF388E3C)),
                            textAlign: TextAlign.right,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  
                  // SALDO
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'SALDO',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            cycle.currency == 'USD' ? Formatters.usd(cycle.netBalance.abs()) : Formatters.cup(cycle.netBalance.abs()),
                            style: Theme.of(context).textTheme.titleMedium?.bold.copyWith(color: balanceColor),
                            textAlign: TextAlign.right,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              
              const SizedBox(height: 12),
              
              // Interpretación del saldo
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(
                    color: balanceColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: balanceColor, width: 1.5),
                  ),
                  child: Text(
                    balanceLabel,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: balanceColor,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
              
              const SizedBox(height: 18),
              const Divider(height: 1),
              const SizedBox(height: 18),
              
              // Información adicional: Tablas y Abonos
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Row(
                    children: [
                      Icon(Icons.receipt_long, size: 16, color: Colors.grey.shade600),
                      const SizedBox(width: 6),
                      Text(
                        'Tablas: ${cycle.tableCount}',
                        style: Theme.of(context).textTheme.bodySmall?.semiBold,
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Icon(Icons.payment, size: 16, color: Colors.grey.shade600),
                      const SizedBox(width: 6),
                      Text(
                        'Abonos: $abonos',
                        style: Theme.of(context).textTheme.bodySmall?.semiBold,
                      ),
                    ],
                  ),
                ],
              ),
              
              const SizedBox(height: 16),
              
              // Botones de exportación
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _exportCyclePdf(cycle),
                      icon: const Icon(Icons.picture_as_pdf, size: 18),
                      label: const Text('PDF'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFD32F2F),
                        side: const BorderSide(color: Color(0xFFD32F2F)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _exportCycleImage(cycle),
                      icon: const Icon(Icons.image, size: 18),
                      label: const Text('IMG'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF7B1FA2),
                        side: const BorderSide(color: Color(0xFF7B1FA2)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () async {
                        final result = await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                            builder: (context) => AccountCycleDetailPage(cycle: cycle),
                          ),
                        );
                        // Si se cerró manualmente, refrescar la lista
                        if (result == true && mounted) {
                          _loadData();
                        }
                      },
                      child: const Text('VER'),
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

  Widget _buildEmptyState() {
    return Center(
      child: Card(
        margin: AppSpacing.paddingLg,
        child: Padding(
          padding: const EdgeInsets.all(48),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.receipt_long, size: 64, color: Colors.grey.shade400),
              const SizedBox(height: 16),
              Text(
                'Sin estados de cuenta',
                style: Theme.of(context).textTheme.titleMedium?.semiBold,
              ),
              const SizedBox(height: 8),
              Text(
                'Aún no hay estados de cuenta registrados',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState(String title, String error, VoidCallback onRetry) {
    return Center(
      child: Card(
        margin: AppSpacing.paddingLg,
        child: Padding(
          padding: const EdgeInsets.all(48),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 64, color: Colors.red.shade400),
              const SizedBox(height: 16),
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.semiBold,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Ocurrió un error al cargar los datos',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _exportCyclePdf(AccountCycle cycle) async {
    try {
      final exportService = context.read<ExportService>();
      await exportService.showCyclePdfPreview(
        context: context,
        cycle: cycle,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error al exportar PDF')),
        );
      }
    }
  }

  void _exportCycleImage(AccountCycle cycle) async {
    try {
      final exportService = context.read<ExportService>();
      await exportService.showCycleImagePreview(
        context: context,
        cycle: cycle,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error al exportar imagen')),
        );
      }
    }
  }
}
