import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:pago_de_facturas/models/client.dart';
import 'package:pago_de_facturas/services/client_service.dart';
import 'package:pago_de_facturas/services/client_ledger_service.dart';
import 'package:pago_de_facturas/services/account_cycle_service.dart';
import 'package:pago_de_facturas/theme.dart';
import 'package:pago_de_facturas/nav.dart';
import 'package:pago_de_facturas/widgets/app_top_bar.dart';
import 'package:pago_de_facturas/utils/formatting.dart';

class ClientsPage extends StatefulWidget {
  const ClientsPage({super.key});

  @override
  State<ClientsPage> createState() => _ClientsPageState();
}

class _ClientsPageState extends State<ClientsPage> {
  List<ClientModel> _clients = [];
  String _query = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final clientService = context.read<ClientService>();
    _clients = await clientService.getAll();
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final cycleService = context.watch<AccountCycleService>();
    final filtered = _clients.where((c) {
      final q = _query.toLowerCase();
      return c.fullName.toLowerCase().contains(q) || c.shortName.toLowerCase().contains(q);
    }).toList()
      ..sort((a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()));

    return Scaffold(
      appBar: const AppTopBar(title: 'Clientes', showBack: true),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final changed = await context.push(AppRoutes.clientForm);
          if (changed == true && mounted) await _load();
        },
        icon: const Icon(Icons.person_add),
        label: const Text('Nuevo cliente'),
      ),
      body: Column(
        children: [
          // Barra de búsqueda
          Container(
            padding: AppSpacing.paddingMd,
            color: Theme.of(context).colorScheme.surface,
            child: TextField(
              decoration: InputDecoration(
                prefixIcon: Icon(Icons.search, color: BrandColors.gray500),
                hintText: 'Buscar por nombre o alias...',
                filled: true,
                fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),

          // Lista de clientes
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? _buildEmptyState()
                    : ListView.separated(
                        padding: AppSpacing.paddingMd,
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final client = filtered[index];
                          return _ClientCardWrapper(
                            client: client,
                            cycleService: cycleService,
                            onTap: () => context.push('${AppRoutes.clientLedger}?clientId=${client.id}').then((_) => _load()),
                            onEdit: () async {
                              final changed = await context.push('${AppRoutes.clientForm}?id=${client.id}');
                              if (changed == true && mounted) await _load();
                            },
                            onDelete: () => _onDeleteClientLongPress(client),
                            onNewTable: () => context.push('${AppRoutes.tableNew}?clientId=${client.id}'),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: AppSpacing.paddingXl,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.people_outline, size: 80, color: BrandColors.gray300),
            const SizedBox(height: 16),
            Text(
              _query.isEmpty ? 'No hay clientes' : 'Sin resultados',
              style: context.textStyles.titleLarge?.semiBold,
            ),
            const SizedBox(height: 8),
            Text(
              _query.isEmpty
                  ? 'Presiona el botón + para agregar tu primer cliente'
                  : 'No se encontraron clientes con ese nombre',
              style: context.textStyles.bodyMedium?.withColor(BrandColors.gray500),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _onDeleteClientLongPress(ClientModel client) async {
    final confirmed = await _showDeleteBottomSheet(client);
    if (confirmed != true) return;

    try {
      await context.read<ClientService>().delete(client.id);
      setState(() => _clients.removeWhere((e) => e.id == client.id));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Cliente "${client.shortName.isNotEmpty ? client.shortName : client.fullName}" eliminado'),
          backgroundColor: BrandColors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo eliminar el cliente. Intenta nuevamente.'),
          backgroundColor: BrandColors.red,
        ),
      );
    }
  }

  Future<bool?> _showDeleteBottomSheet(ClientModel client) async {
    return showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(AppRadius.lg),
          topRight: Radius.circular(AppRadius.lg),
        ),
      ),
      builder: (context) {
        return Padding(
          padding: AppSpacing.paddingLg,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.delete_forever, color: BrandColors.red, size: 28),
                  const SizedBox(width: 12),
                  Text('Eliminar cliente', style: context.textStyles.titleLarge?.bold),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                '¿Seguro que deseas eliminar a "${client.fullName}"? Esta acción no se puede deshacer.',
                style: context.textStyles.bodyMedium,
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => context.pop(false),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: BrandColors.red,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => context.pop(true),
                      child: const Text('Eliminar'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }
}

void _showMoreOptions(BuildContext context, ClientModel client, VoidCallback onEdit, VoidCallback onNewTable) {
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.only(
        topLeft: Radius.circular(AppRadius.lg),
        topRight: Radius.circular(AppRadius.lg),
      ),
    ),
    builder: (context) => Padding(
      padding: AppSpacing.paddingLg,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: Icon(Icons.edit, color: BrandColors.blue),
            title: const Text('Editar cliente'),
            onTap: () {
              context.pop();
              onEdit();
            },
          ),
          ListTile(
            leading: Icon(Icons.add_box, color: BrandColors.green),
            title: const Text('Nueva tabla'),
            onTap: () {
              context.pop();
              onNewTable();
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

/// Card moderno de cliente con mejor visualización de balance
class _ClientCard extends StatelessWidget {
  final ClientModel client;
  final double usdBalance;
  final double cupBalance;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onNewTable;

  const _ClientCard({
    required this.client,
    required this.usdBalance,
    required this.cupBalance,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    required this.onNewTable,
  });

  @override
  Widget build(BuildContext context) {
    final hasBalance = usdBalance.abs() > 0.001 || cupBalance.abs() > 0.001;
    
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onDelete,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header: nombre y badges de balance
              Row(
                children: [
                  // Avatar con inicial
                  Container(
                    width: 48,
                    height: 48,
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
                        client.fullName.isNotEmpty ? client.fullName[0].toUpperCase() : '?',
                        style: context.textStyles.titleLarge?.bold.withColor(Colors.white),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  
                  // Nombre y alias
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          client.fullName,
                          style: context.textStyles.titleMedium?.semiBold,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (client.shortName.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            client.shortName,
                            style: context.textStyles.bodySmall?.withColor(BrandColors.gray500),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                  
                  // Badges de balance
                  if (hasBalance)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (usdBalance.abs() > 0.001)
                          _BalanceBadge(
                            amount: Formatters.usd(usdBalance),
                            isPositive: usdBalance > 0,
                          ),
                        if (cupBalance.abs() > 0.001) ...[
                          if (usdBalance.abs() > 0.001) const SizedBox(height: 4),
                          _BalanceBadge(
                            amount: Formatters.cup(cupBalance),
                            isPositive: cupBalance > 0,
                          ),
                        ],
                      ],
                    ),
                ],
              ),

              // Notas (si existen)
              if (client.notes != null && client.notes!.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: BrandColors.gray100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.note_outlined, size: 16, color: BrandColors.gray600),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          client.notes!,
                          style: context.textStyles.bodySmall?.withColor(BrandColors.gray700),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // Botones de acción
              Row(
                children: [
                  // Botón secundario para más opciones
                  OutlinedButton.icon(
                    onPressed: () => _showMoreOptions(context, client, onEdit, onNewTable),
                    icon: const Icon(Icons.more_horiz, size: 18),
                    label: const Text('Más'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Botón principal de abono
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        context.push('${AppRoutes.clientAbono}?clientId=${client.id}');
                      },
                      icon: const Icon(Icons.payment, size: 18),
                      label: const Text('Abono'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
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
}

/// Wrapper que calcula saldos activos de forma asíncrona
class _ClientCardWrapper extends StatelessWidget {
  final ClientModel client;
  final AccountCycleService cycleService;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onNewTable;

  const _ClientCardWrapper({
    required this.client,
    required this.cycleService,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    required this.onNewTable,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, double>>(
      future: _loadActiveBalances(),
      builder: (context, snapshot) {
        final usdBalance = snapshot.data?['USD'] ?? 0.0;
        final cupBalance = snapshot.data?['CUP'] ?? 0.0;
        
        return _ClientCard(
          client: client,
          usdBalance: usdBalance,
          cupBalance: cupBalance,
          onTap: onTap,
          onEdit: onEdit,
          onDelete: onDelete,
          onNewTable: onNewTable,
        );
      },
    );
  }
  
  Future<Map<String, double>> _loadActiveBalances() async {
    final usdActive = await cycleService.getActiveBalance(client.id, 'USD');
    final cupActive = await cycleService.getActiveBalance(client.id, 'CUP');
    return {'USD': usdActive, 'CUP': cupActive};
  }
}

/// Badge de balance con color semántico
class _BalanceBadge extends StatelessWidget {
  final String amount;
  final bool isPositive;

  const _BalanceBadge({required this.amount, required this.isPositive});

  @override
  Widget build(BuildContext context) {
    final color = isPositive ? BrandColors.orange : BrandColors.green;
    final icon = isPositive ? Icons.arrow_upward : Icons.arrow_downward;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                amount,
                style: context.textStyles.labelMedium?.bold.withColor(color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
