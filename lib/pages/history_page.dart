import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:pago_de_facturas/models/client.dart';
import 'package:pago_de_facturas/models/payment_table.dart';
import 'package:pago_de_facturas/services/client_service.dart';
import 'package:pago_de_facturas/services/export_service.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cross_file/cross_file.dart';
import 'package:printing/printing.dart';
import 'package:pago_de_facturas/services/payment_table_service.dart';
import 'package:pago_de_facturas/services/client_ledger_service.dart';
import 'package:pago_de_facturas/services/account_cycle_service.dart';
import 'package:pago_de_facturas/utils/formatting.dart';
import 'package:pago_de_facturas/widgets/app_top_bar.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  List<PaymentTableModel> _tables = [];
  List<ClientModel> _clients = [];
  String? _clientFilter;
  PaymentType? _typeFilter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _tables = await context.read<PaymentTableService>().getAllTables();
    _clients = await context.read<ClientService>().getAll();
    setState(() {});
  }

  /// Helper seguro para obtener información de display de tabla sin construir TableAccountInfo manual
  ({double totalAmount, double appliedAmount, double remainingAmount, String status}) _safeGetTableDisplayInfo(
    ClientLedgerService ledgerService,
    String tableId,
    double tableTotal,
  ) {
    try {
      final info = ledgerService.getTableAccountInfo(tableId, tableTotal);
      return (
        totalAmount: info.totalAmount,
        appliedAmount: info.appliedAmount,
        remainingAmount: info.remainingAmount,
        status: info.status,
      );
    } catch (e) {
      return (
        totalAmount: tableTotal,
        appliedAmount: 0.0,
        remainingAmount: tableTotal,
        status: 'OPEN',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    final ledgerService = context.watch<ClientLedgerService>();
    
    // Combine filters and de-duplicate by id (defensive against legacy duplicates)
    final filtered = _tables.where((t) => (_clientFilter == null || t.clientId == _clientFilter) && (_typeFilter == null || t.paymentType == _typeFilter)).toList();
    final uniqueById = {for (final t in filtered) t.id: t}.values.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return Scaffold(
      appBar: const AppTopBar(title: 'Historial', showBack: true),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Expanded(
                  child: DropdownButtonFormField<String?>(
                    value: _clientFilter,
                    isDense: true,
                    isExpanded: true,
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Todos', maxLines: 1, overflow: TextOverflow.ellipsis)),
                      ..._clients.map((c) => DropdownMenuItem(value: c.id, child: Text(c.shortName, maxLines: 1, overflow: TextOverflow.ellipsis)))
                    ],
                    onChanged: (v) => setState(() => _clientFilter = v),
                    decoration: const InputDecoration(
                      labelText: 'Cliente',
                      contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<PaymentType?>(
                    value: _typeFilter,
                    isDense: true,
                    isExpanded: true,
                    items: const [
                      DropdownMenuItem(value: null, child: Text('Todos', maxLines: 1, overflow: TextOverflow.ellipsis)),
                      DropdownMenuItem(value: PaymentType.cup, child: Text('CUP', maxLines: 1, overflow: TextOverflow.ellipsis)),
                      DropdownMenuItem(value: PaymentType.usd, child: Text('USD', maxLines: 1, overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) => setState(() => _typeFilter = v),
                    decoration: const InputDecoration(
                      labelText: 'Tipo',
                      contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    ),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.separated(
              itemCount: uniqueById.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                // Proteger cada card con try/catch para evitar que una tabla dañada rompa todo
                try {
                  final t = uniqueById[index];
                  
                  // Resolución segura del cliente sin usar .first
                  ClientModel client;
                  try {
                    client = _clients.firstWhere((c) => c.id == t.clientId);
                  } catch (e) {
                    // Cliente no encontrado: usar placeholder
                    client = ClientModel(
                      id: 'unknown',
                      shortName: 'Cliente desconocido',
                      fullName: 'Desconocido',
                      createdAt: DateTime.now(),
                    );
                  }
                  
                  final totalAmount = t.paymentType == PaymentType.cup ? (t.totalFinalCup ?? 0.0) : (t.totalFinalUsd ?? 0.0);
                  final currency = t.paymentType == PaymentType.cup ? 'CUP' : 'USD';
                  
                  // Obtener info de display con fallback seguro
                  final displayInfo = _safeGetTableDisplayInfo(ledgerService, t.id, totalAmount);
                  
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: Column(
                        children: [
                          ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(t.tableName, maxLines: 1, overflow: TextOverflow.ellipsis),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: displayInfo.status == 'OPEN' ? Colors.orange.shade100 : Colors.green.shade100,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    displayInfo.status,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: displayInfo.status == 'OPEN' ? Colors.orange.shade900 : Colors.green.shade900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${client.shortName} • ${Formatters.date(t.date)} • $currency',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Total: ${currency == 'CUP' ? Formatters.cup(displayInfo.totalAmount) : Formatters.usd(displayInfo.totalAmount)} • Abonado: ${currency == 'CUP' ? Formatters.cup(displayInfo.appliedAmount) : Formatters.usd(displayInfo.appliedAmount)} • Restante: ${currency == 'CUP' ? Formatters.cup(displayInfo.remainingAmount) : Formatters.usd(displayInfo.remainingAmount)}',
                                  style: const TextStyle(fontSize: 12),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(left: 12, right: 12, bottom: 8),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(
                            tooltip: 'Vista previa PDF',
                            icon: Icon(Icons.picture_as_pdf, color: color.primary),
                            onPressed: () async {
                            final rows = await context.read<PaymentTableService>().getRowsByTable(t.id);
                            if (rows.isEmpty) {
                              if (!mounted) return;
                              showDialog<void>(
                                context: context,
                                builder: (c) => AlertDialog(
                                  title: const Text('No hay filas'),
                                  content: const Text('Agrega al menos una fila antes de exportar.'),
                                  actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Entendido'))],
                                ),
                              );
                              return;
                            }
                            await ExportService().showPdfPreview(context: context, client: client, table: t, rows: rows);
                            },
                          ),
                          IconButton(
                            tooltip: 'Vista previa Imagen',
                            icon: Icon(Icons.image, color: color.tertiary),
                            onPressed: () async {
                            final rows = await context.read<PaymentTableService>().getRowsByTable(t.id);
                            if (rows.isEmpty) {
                              if (!mounted) return;
                              showDialog<void>(
                                context: context,
                                builder: (c) => AlertDialog(
                                  title: const Text('No hay filas'),
                                  content: const Text('Agrega al menos una fila antes de exportar.'),
                                  actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Entendido'))],
                                ),
                              );
                              return;
                            }
                            await ExportService().showImagePreview(context: context, client: client, table: t, rows: rows);
                            },
                          ),
                          IconButton(
                            tooltip: 'Editar',
                            icon: const Icon(Icons.edit, color: Color(0xFFFFB74D)),
                            onPressed: () async {
                              // Verificar si la tabla pertenece a un negocio cerrado
                              final cycleService = context.read<AccountCycleService>();
                              final currency = t.paymentType == PaymentType.cup ? 'CUP' : 'USD';
                              final cycles = await cycleService.getCyclesForClient(t.clientId, client.fullName, currency);
                              
                              bool isInClosedCycle = false;
                              for (final cycle in cycles) {
                                if (cycle.isClosed && cycle.tableIds.contains(t.id)) {
                                  isInClosedCycle = true;
                                  break;
                                }
                              }
                              
                              // Si está en un negocio cerrado, mostrar advertencia
                              if (isInClosedCycle) {
                                if (!mounted) return;
                                final shouldContinue = await showDialog<bool>(
                                  context: context,
                                  builder: (c) => AlertDialog(
                                    title: const Text('Advertencia'),
                                    content: const Text('Editar esta tabla puede recalcular el negocio y modificar el historial documental.'),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(c, false),
                                        child: const Text('Cancelar'),
                                      ),
                                      FilledButton(
                                        onPressed: () => Navigator.pop(c, true),
                                        child: const Text('Continuar'),
                                      ),
                                    ],
                                  ),
                                );
                                if (shouldContinue != true) return;
                              }
                              
                              // Navegar al editor con el tableId
                              if (!mounted) return;
                              context.push('/tables/new?tableId=${t.id}');
                            },
                          ),
                          IconButton(
                            tooltip: 'Eliminar',
                            icon: Icon(Icons.delete, color: color.error),
                            onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (c) => AlertDialog(
                                title: const Text('Eliminar tabla'),
                                content: const Text('¿Eliminar esta tabla?\n\nEsto borrará:\n• Las filas de la tabla\n• Los movimientos contables relacionados\n\nEsta acción no se puede deshacer.'),
                                actions: [
                                  TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
                                  FilledButton(
                                    style: FilledButton.styleFrom(backgroundColor: color.error),
                                    onPressed: () => Navigator.pop(c, true),
                                    child: const Text('Eliminar'),
                                  ),
                                ],
                              ),
                            );
                            if (ok == true) {
                              try {
                                await context.read<PaymentTableService>().deleteTable(t.id);
                                await _load();
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tabla eliminada')));
                              } catch (e) {
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo eliminar. Intenta nuevamente.')));
                              }
                            }
                            },
                          ),
                        ]),
                          ),
                        ],
                      ),
                    ),
                  );
                } catch (e) {
                  return Card(
                    color: Colors.red.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.error_outline, color: Colors.red),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Información incompleta',
                                  style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'No se pudo cargar la información de esta tabla. Por favor contacta soporte técnico.',
                            style: TextStyle(fontSize: 12, color: Colors.red.shade700),
                          ),
                        ],
                      ),
                    ),
                  );
                }
              },
            ),
          )
        ]),
      ),
    );
  }
}
