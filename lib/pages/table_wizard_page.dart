import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cross_file/cross_file.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:pago_de_facturas/models/client.dart';
import 'package:pago_de_facturas/models/payment_row.dart';
import 'package:pago_de_facturas/models/payment_table.dart';
import 'package:pago_de_facturas/services/client_service.dart';
import 'package:pago_de_facturas/services/export_service.dart';
import 'package:pago_de_facturas/services/payment_table_service.dart';
import 'package:pago_de_facturas/services/advance_payment_service.dart';
import 'package:pago_de_facturas/services/client_ledger_service.dart';
import 'package:pago_de_facturas/models/client_ledger_entry.dart';
import 'package:pago_de_facturas/theme.dart';
import 'package:pago_de_facturas/utils/calculation.dart';
import 'package:pago_de_facturas/utils/formatting.dart';
import 'package:pago_de_facturas/widgets/app_top_bar.dart';

class TableWizardPage extends StatefulWidget {
  const TableWizardPage({super.key, this.presetClientId, this.tableId});
  final String? presetClientId;
  final String? tableId;

  @override
  State<TableWizardPage> createState() => _TableWizardPageState();
}

class _TableWizardPageState extends State<TableWizardPage> {
  int _step = 0;
  // Step 1
  final _tableName = TextEditingController(text: 'Detalles de Pagos');
  DateTime _date = DateTime.now();
  ClientModel? _client;
  PaymentType _type = PaymentType.cup;
  final _percent = TextEditingController(text: '6');
  final _cupRate = TextEditingController(text: '487');

  // Step 2 rows
  final List<PaymentRowModel> _rows = [];

  // Persisted table id to avoid duplicates on re-export
  String? _createdTableId;

  // Estado de carga para modo edición
  bool _isLoading = true;
  
  // Estado de error de carga
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _preload();
    _percent.addListener(_recomputeRows);
    _cupRate.addListener(_recomputeRows);
  }

  @override
  void didUpdateWidget(TableWizardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    
    // Si cambió el tableId o el presetClientId, recargar datos
    if (oldWidget.tableId != widget.tableId || oldWidget.presetClientId != widget.presetClientId) {
      // Resetear estado para evitar mezcla de datos
      setState(() {
        _createdTableId = null;
        _rows.clear();
        _client = null;
        _tableName.text = 'Detalles de Pagos';
        _date = DateTime.now();
        _type = PaymentType.cup;
        _percent.text = '6';
        _cupRate.text = '487';
        _isLoading = true;
        _loadError = null;
        _step = 0;
      });
      
      // Volver a cargar con los nuevos parámetros
      _preload();
    }
  }

  Future<void> _preload() async {
    final clients = await context.read<ClientService>().getAll();
    if (clients.isEmpty) {
      setState(() => _isLoading = false);
      return;
    }
    
    // MODO EDICIÓN: Cargar datos de tabla existente
    if (widget.tableId != null) {
      final tableService = context.read<PaymentTableService>();
      final table = await tableService.getTableById(widget.tableId!);
      
      if (table != null) {
        _createdTableId = table.id;
        _tableName.text = table.tableName;
        _date = table.date;
        _type = table.paymentType;
        _percent.text = table.percentApplied.toString();
        if (table.cupRateApplied != null) {
          _cupRate.text = table.cupRateApplied.toString();
        }
        
        // Cargar cliente
        _client = clients.firstWhere((c) => c.id == table.clientId, orElse: () => clients.first);
        
        // Cargar filas existentes
        final rows = await tableService.getRowsByTable(table.id);
        _rows.clear();
        _rows.addAll(rows);
        
        setState(() {
          _isLoading = false;
          _loadError = null;
        });
        return;
      } else {
        // TABLA NO ENCONTRADA: Mostrar error en vez de caer a modo creación
        setState(() {
          _isLoading = false;
          _loadError = 'No se pudo cargar la tabla para editar';
        });
        return;
      }
    }
    
    // MODO CREACIÓN: Comportamiento original
    if (widget.presetClientId != null) {
      _client = clients.firstWhere((c) => c.id == widget.presetClientId, orElse: () => clients.first);
    } else {
      _client = clients.first;
    }
    // Auto-fill table name with client when preset present and user hasn't changed it
    if (_client != null) {
      final defaultTitle = 'Detalles de Pagos';
      final current = _tableName.text.trim();
      if (current.isEmpty || current == defaultTitle) {
        _tableName.text = 'Detalles de Pagos - ${_client!.fullName}';
      }
    }
    setState(() {
      _isLoading = false;
      _loadError = null;
    });
  }

  void _onClientChange(ClientModel client) {
    setState(() {
      _client = client;
    });
  }

  double get _percentValue => double.tryParse(_percent.text.replaceAll(',', '.')) ?? 0;
  double? get _cupRateValue => _type == PaymentType.cup ? double.tryParse(_cupRate.text.replaceAll(',', '.')) : null;

  // Totals
  double get _totalBaseUsd => _rows.fold(0, (sum, r) => sum + r.baseAmountUsd);
  double get _totalPlusUsd => _rows.fold(0, (sum, r) => sum + r.amountPlusPercentUsd);
  double? get _totalCup => _type == PaymentType.cup ? _rows.fold<double?>(0, (sum, r) => (sum ?? 0) + (r.resultCup ?? 0)) : null;

  void _recomputeRows() {
    setState(() {
      for (var i = 0; i < _rows.length; i++) {
        final r = _rows[i];
        final plus = Calculator.plusPercent(r.baseAmountUsd, _percentValue);
        final cup = Calculator.toCupIfNeeded(amountPlusPercentUsd: plus, type: _type, cupRate: _cupRateValue);
        _rows[i] = r.copyWith(amountPlusPercentUsd: plus, resultCup: cup);
      }
    });
  }

  Future<void> _addOrEditRow({PaymentRowModel? existing}) async {
    final senderCtrl = TextEditingController(text: existing?.sender ?? '');
    final receiverCtrl = TextEditingController(text: existing?.receiver ?? '');
    final countryCtrl = TextEditingController(text: existing?.country ?? 'España');
    final baseCtrl = TextEditingController(text: existing?.baseAmountUsd.toStringAsFixed(2) ?? '0');

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 12,
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(existing == null ? 'Agregar fila' : 'Editar fila', style: Theme.of(context).textTheme.titleLarge),
            TextField(controller: senderCtrl, decoration: const InputDecoration(labelText: 'Remitente')),
            TextField(controller: receiverCtrl, decoration: const InputDecoration(labelText: 'Beneficiario')),
            TextField(controller: countryCtrl, decoration: const InputDecoration(labelText: 'País')),
            TextField(
              controller: baseCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Monto base (USD)'),
            ),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () {
                  final base = double.tryParse(baseCtrl.text.replaceAll(',', '.')) ?? 0;
                  final plus = Calculator.plusPercent(base, _percentValue);
                  final cup = Calculator.toCupIfNeeded(
                    amountPlusPercentUsd: plus,
                    type: _type,
                    cupRate: _cupRateValue,
                  );
                  setState(() {
                    if (existing == null) {
                      _rows.add(PaymentRowModel(
                        id: UniqueKey().toString(),
                        tableId: 'temp',
                        sender: senderCtrl.text.trim(),
                        receiver: receiverCtrl.text.trim(),
                        country: countryCtrl.text.trim(),
                        baseAmountUsd: base,
                        amountPlusPercentUsd: plus,
                        resultCup: cup,
                      ));
                    } else {
                      final idx = _rows.indexWhere((r) => r.id == existing.id);
                      _rows[idx] = existing.copyWith(
                        sender: senderCtrl.text.trim(),
                        receiver: receiverCtrl.text.trim(),
                        country: countryCtrl.text.trim(),
                        baseAmountUsd: base,
                        amountPlusPercentUsd: plus,
                        resultCup: cup,
                      );
                    }
                  });
                  Navigator.pop(context);
                },
                child: const Text('Guardar'),
              )
            ]),
          ]),
        );
      },
    );
  }

  void _duplicateRow(PaymentRowModel r) => setState(() => _rows.add(r.copyWith(id: UniqueKey().toString())));
  void _deleteRow(PaymentRowModel r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Eliminar fila'),
        content: const Text('¿Confirmas eliminar esta fila?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Eliminar')),
        ],
      ),
    );
    if (ok == true) setState(() => _rows.removeWhere((x) => x.id == r.id));
  }

  /// Guarda la tabla en el historial sin exportar
  Future<void> _saveOnly() async {
    if (_client == null) return;
    if (_rows.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('No hay filas'),
          content: const Text('Agrega al menos una fila antes de guardar.'),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Entendido'))],
        ),
      );
      return;
    }

    await _saveTableToHistory();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tabla guardada en el historial')),
      );
    }
  }

  /// Muestra preview y solo guarda en historial si se comparte
  Future<void> _persistAndExport({required bool asPng}) async {
    if (_client == null) return;
    if (_rows.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('No hay filas'),
          content: const Text('Agrega al menos una fila antes de exportar.'),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Entendido'))],
        ),
      );
      return;
    }

    // Generar el PDF primero para el preview
    final exporter = ExportService();
    final tempTable = PaymentTableModel(
      id: 'temp',
      clientId: _client!.id,
      tableName: _tableName.text.trim(),
      date: _date,
      paymentType: _type,
      percentApplied: _percentValue,
      cupRateApplied: _cupRateValue,
      totalBaseUsd: _totalBaseUsd,
      totalPlusPercentUsd: _totalPlusUsd,
      totalFinalCup: _type == PaymentType.cup ? _totalCup : null,
      totalFinalUsd: _type == PaymentType.usd ? _totalPlusUsd : null,
      createdAt: DateTime.now(),
    );

    final pdfBytes = await exporter.buildPdf(client: _client!, table: tempTable, rows: _rows);

    if (!mounted) return;

    if (asPng) {
      // Mostrar preview de imagen en pantalla completa
      final pngBytes = await exporter.exportPngBytesFromPdf(pdfBytes, dpi: 300);
      if (!mounted) return;
      
      final shouldShare = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (ctx) => _NewPaymentImagePreviewPage(
            imageBytes: pngBytes,
            table: tempTable,
            client: _client!,
          ),
        ),
      );

      if (shouldShare == true) {
        // Guardar en historial y compartir
        await _saveTableToHistory();
        if (!mounted) return;
        
        final tableService = context.read<PaymentTableService>();
        final client = _client!;
        final updated = await tableService.getTableById(_createdTableId!);
        final rows = await tableService.getRowsByTable(_createdTableId!);
        
        final savedPath = await exporter.exportPngAndSave(client: client, table: updated!, rows: rows);
        await Share.shareXFiles([
          savedPath != null 
            ? XFile(savedPath, mimeType: 'image/png')
            : XFile.fromData(pngBytes, name: 'imagen.png', mimeType: 'image/png')
        ]);
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Tabla guardada y compartida')),
          );
        }
      }
    } else {
      // Mostrar preview de PDF usando pantalla completa
      final name = '${_tableName.text.trim()}.pdf';
      if (!mounted) return;
      
      final shouldShare = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (ctx) => Scaffold(
            appBar: AppBar(
              title: const Text('Vista previa PDF'),
              backgroundColor: Theme.of(ctx).colorScheme.primaryContainer,
            ),
            body: PdfPreview(
              build: (format) => pdfBytes,
              initialPageFormat: PdfPageFormat.a4.landscape,
              canChangeOrientation: false,
              canChangePageFormat: false,
              canDebug: false,
              pdfFileName: name,
              actions: [
                PdfPreviewAction(
                  icon: const Icon(Icons.share),
                  onPressed: (context, build, pageFormat) async {
                    Navigator.pop(context, true);
                  },
                )
              ],
            ),
          ),
        ),
      );

      if (shouldShare == true) {
        // Guardar en historial y compartir
        await _saveTableToHistory();
        if (!mounted) return;
        
        final tableService = context.read<PaymentTableService>();
        final client = _client!;
        final updated = await tableService.getTableById(_createdTableId!);
        final rows = await tableService.getRowsByTable(_createdTableId!);
        
        await exporter.exportPdfAndShare(client: client, table: updated!, rows: rows);
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Tabla guardada y compartida')),
          );
        }
      }
    }
  }

  /// Guarda la tabla en el historial (método auxiliar usado por _saveOnly y _persistAndExport)
  Future<void> _saveTableToHistory() async {
    if (_client == null) return;

    final tableService = context.read<PaymentTableService>();
    final advanceService = context.read<AdvancePaymentService>();
    PaymentTableModel tableModel;
    
    // Verificar si hay saldo disponible y preguntar si desea aplicarlo
    double saldoApplied = 0;
    if (_createdTableId == null && _client != null) {
      // Obtener el saldo disponible en la misma moneda de la tabla
      final tableCurrency = _type == PaymentType.cup ? 'CUP' : 'USD';
      final availableBalance = advanceService.getAvailableBalance(_client!.id, currency: tableCurrency);
      
      // Solo preguntar si hay saldo disponible en la moneda correcta
      if (availableBalance > 0) {
        final totalToPay = _type == PaymentType.cup ? (_totalCup ?? 0) : _totalPlusUsd;
        final shouldApply = await _showApplySaldoDialog(availableBalance, totalToPay, tableCurrency);
        if (shouldApply != null && shouldApply > 0) {
          saldoApplied = shouldApply;
        }
      }
    }

    if (_createdTableId == null) {
      // First save: create table and rows
      final table = await tableService.createTable(
        clientId: _client!.id,
        tableName: _tableName.text.trim(),
        date: _date,
        paymentType: _type,
        percentApplied: _percentValue,
        cupRateApplied: _cupRateValue,
      );
      _createdTableId = table.id;

      await tableService.replaceRowsForTable(
        table.id,
        _rows
            .map((r) => r.copyWith(
                  id: UniqueKey().toString(),
                  tableId: table.id,
                ))
            .toList(),
      );
      tableModel = table;
    } else {
      // Re-save: reuse table, update its data and rows
      final existing = await tableService.getTableById(_createdTableId!);
      tableModel = (existing ?? PaymentTableModel(
        id: _createdTableId!,
        clientId: _client!.id,
        tableName: _tableName.text.trim(),
        date: _date,
        paymentType: _type,
        percentApplied: _percentValue,
        cupRateApplied: _cupRateValue,
        totalBaseUsd: 0,
        totalPlusPercentUsd: 0,
        totalFinalCup: _type == PaymentType.cup ? 0 : null,
        totalFinalUsd: _type == PaymentType.usd ? 0 : null,
        createdAt: DateTime.now(),
      ));

      // Always keep current metadata as user may have changed fields
      tableModel = tableModel.copyWith(
        clientId: _client!.id,
        tableName: _tableName.text.trim(),
        date: _date,
        paymentType: _type,
        percentApplied: _percentValue,
        cupRateApplied: _cupRateValue,
      );

      await tableService.replaceRowsForTable(
        tableModel.id,
        _rows
            .map((r) => r.copyWith(
                  id: UniqueKey().toString(),
                  tableId: tableModel.id,
                ))
            .toList(),
      );
    }

    // Update totals (single source of truth based on rows)
    final updated = tableModel.copyWith(
      totalBaseUsd: _totalBaseUsd,
      totalPlusPercentUsd: _totalPlusUsd,
      totalFinalCup: _type == PaymentType.cup ? _totalCup : null,
      totalFinalUsd: _type == PaymentType.usd ? _totalPlusUsd : null,
    );
    
    // CENTRALIZADO: updateTable() ya sincroniza automáticamente con el ledger
    await tableService.updateTable(updated);
    
    final ledgerService = context.read<ClientLedgerService>();
    final tableCurrency = _type == PaymentType.cup ? 'CUP' : 'USD';
    
    // Registrar uso de saldo si se aplicó
    if (saldoApplied > 0) {
      await advanceService.useSaldo(
        clientId: _client!.id,
        paymentTableId: updated.id,
        amountUsed: saldoApplied,
        currency: tableCurrency,
        date: _date,
      );
      
      // Registrar el movimiento de aplicación de saldo en el ledger
      await ledgerService.addMovement(
        clientId: _client!.id,
        date: _date,
        amount: saldoApplied, // Positivo = usó saldo para cubrir deuda
        currency: tableCurrency,
        type: ClientMovementType.balanceApplied,
        description: 'Aplicación de saldo a tabla: ${_tableName.text.trim()}',
        relatedTableId: updated.id,
      );
      
      if (mounted) {
        final formatter = tableCurrency == 'USD' ? Formatters.usd : Formatters.cup;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saldo aplicado: ${formatter(saldoApplied)}')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCup = _type == PaymentType.cup;
    final isEditMode = widget.tableId != null;
    
    // Mostrar pantalla de error si hay error de carga
    if (_loadError != null) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.pop(),
          ),
          title: const Text('Error'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 64,
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(height: 24),
                Text(
                  _loadError!,
                  style: Theme.of(context).textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Text(
                  'La tabla que intentas editar no se encuentra o fue eliminada.',
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                FilledButton.icon(
                  onPressed: () => context.pop(),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Volver'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    
    // Mostrar loader mientras carga datos en modo edición
    if (_isLoading && isEditMode) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.pop(),
          ),
          title: const Text('Editar Tabla de Pagos'),
        ),
        body: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }
    
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        title: Text(isEditMode ? 'Editar Tabla de Pagos' : 'Nueva Tabla de Pagos'),
        actions: [
          if (_step == 1 && _rows.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.save),
              onPressed: _saveOnly,
              tooltip: isEditMode ? 'Guardar cambios' : 'Guardar en historial',
            ),
        ],
      ),
      body: Column(
        children: [
          // Indicador visual de modo edición
          if (isEditMode)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.secondaryContainer.withValues(alpha: 0.5),
                border: Border(
                  bottom: BorderSide(
                    color: Theme.of(context).colorScheme.secondary.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.edit_outlined,
                    size: 18,
                    color: Theme.of(context).colorScheme.secondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Editando operación existente',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSecondaryContainer,
                      fontWeight: FontWeight.w500,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: Stepper(
        currentStep: _step,
        onStepContinue: () {
          if (_step == 0) setState(() => _step = 1);
        },
        onStepCancel: () {
          if (_step == 1) setState(() => _step = 0); else context.pop();
        },
        controlsBuilder: (context, details) {
          return Row(children: [
            const Spacer(),
            if (_step == 0)
              FilledButton.icon(onPressed: details.onStepContinue, icon: const Icon(Icons.arrow_forward), label: const Text('Siguiente')),
            if (_step == 1) ...[
              FilledButton.icon(
                onPressed: () => _persistAndExport(asPng: false),
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('Exportar PDF'),
              ),
              const SizedBox(width: 8),
              Builder(builder: (context) {
                final scheme = Theme.of(context).colorScheme;
                return OutlinedButton.icon(
                  onPressed: () => _persistAndExport(asPng: true),
                  icon: Icon(Icons.image, color: scheme.tertiary),
                  label: Text('Exportar Imagen', style: TextStyle(color: scheme.tertiary)),
                  style: OutlinedButton.styleFrom(side: BorderSide(color: scheme.tertiary.withValues(alpha: 0.6))),
                );
              }),
            ]
          ]);
        },
        steps: [
          Step(
            title: const Text('Datos generales'),
            isActive: _step == 0,
            content: _StepGeneral(
              tableName: _tableName,
              date: _date,
              onDateChange: (d) => setState(() => _date = d),
              onClientChange: _onClientChange,
              selectedClient: _client,
              percent: _percent,
              cupRate: _cupRate,
              type: _type,
              onTypeChange: (t) => setState(() => _type = t),
            ),
          ),
          Step(
            title: const Text('Filas de pagos'),
            isActive: _step == 1,
            content: Column(children: [
              Row(children: [
                FilledButton.icon(onPressed: () => _addOrEditRow(), icon: const Icon(Icons.add), label: const Text('Agregar fila')),
              ]),
              const SizedBox(height: 12),
              _RowsTable(
                rows: _rows,
                onEdit: (r) => _addOrEditRow(existing: r),
                onDuplicate: _duplicateRow,
                onDelete: _deleteRow,
                isCup: isCup,
                totalBase: _totalBaseUsd,
                totalPlus: _totalPlusUsd,
                totalCup: _totalCup,
              ),
              const SizedBox(height: 16),
              _TotalsBanner(isCup: isCup, totalCup: _totalCup, totalUsd: _totalPlusUsd),
            ]),
          ),
        ],
      ),
          ),
        ],
      ),
    );
  }
  
  /// Muestra un diálogo para aplicar saldo a favor a la tabla
  Future<double?> _showApplySaldoDialog(double availableBalance, double totalToPay, String currency) async {
    final amountController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    
    final maxApplicable = availableBalance < totalToPay ? availableBalance : totalToPay;
    final formatter = currency == 'USD' ? Formatters.usd : Formatters.cup;
    
    return showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Aplicar Saldo a Favor'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'El cliente tiene un saldo disponible de ${formatter(availableBalance)}',
                style: const TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 8),
              Text(
                'Total a pagar: ${formatter(totalToPay)}',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: amountController,
                decoration: InputDecoration(
                  labelText: 'Monto a aplicar ($currency)',
                  prefixText: currency == 'USD' ? '\$ ' : 'CUP ',
                  border: const OutlineInputBorder(),
                  helperText: 'Máximo: ${formatter(maxApplicable)}',
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (v) {
                  if (v == null || v.isEmpty) return 'Requerido';
                  final amount = double.tryParse(v);
                  if (amount == null || amount <= 0) return 'Monto inválido';
                  if (amount > availableBalance) return 'Excede saldo disponible';
                  if (amount > totalToPay) return 'Excede total a pagar';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  ActionChip(
                    label: const Text('25%'),
                    onPressed: () => amountController.text = (maxApplicable * 0.25).toStringAsFixed(2),
                  ),
                  ActionChip(
                    label: const Text('50%'),
                    onPressed: () => amountController.text = (maxApplicable * 0.50).toStringAsFixed(2),
                  ),
                  ActionChip(
                    label: const Text('75%'),
                    onPressed: () => amountController.text = (maxApplicable * 0.75).toStringAsFixed(2),
                  ),
                  ActionChip(
                    label: const Text('100%'),
                    onPressed: () => amountController.text = maxApplicable.toStringAsFixed(2),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 0.0), // No aplicar nada
            child: const Text('No aplicar'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                final amount = double.parse(amountController.text);
                Navigator.pop(ctx, amount);
              }
            },
            child: const Text('Aplicar'),
          ),
        ],
      ),
    );
  }
}

class _StepGeneral extends StatelessWidget {
  final TextEditingController tableName;
  final DateTime date;
  final ValueChanged<DateTime> onDateChange;
  final ClientModel? selectedClient;
  final ValueChanged<ClientModel> onClientChange;
  final TextEditingController percent;
  final TextEditingController cupRate;
  final PaymentType type;
  final ValueChanged<PaymentType> onTypeChange;

  const _StepGeneral({
    required this.tableName,
    required this.date,
    required this.onDateChange,
    required this.selectedClient,
    required this.onClientChange,
    required this.percent,
    required this.cupRate,
    required this.type,
    required this.onTypeChange,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Datos generales
      Text('Datos generales', style: text.titleMedium?.semiBold),
      const SizedBox(height: 8),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            TextField(controller: tableName, decoration: const InputDecoration(labelText: 'Nombre de la tabla')),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) onDateChange(picked);
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: 'Fecha'),
                    child: Text(Formatters.date(date), overflow: TextOverflow.ellipsis),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: _ClientDropdown(selected: selectedClient, onChanged: onClientChange)),
            ]),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      // Tipo de pago
      Text('Tipo de pago', style: text.titleMedium?.semiBold),
      const SizedBox(height: 8),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(
              label: const Text('Pago en CUP'),
              selected: type == PaymentType.cup,
              onSelected: (_) => onTypeChange(PaymentType.cup),
            ),
            ChoiceChip(
              label: const Text('Pago en USD'),
              selected: type == PaymentType.usd,
              onSelected: (_) => onTypeChange(PaymentType.usd),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      // Porcentaje y tasa
      Text('% y Tasa', style: text.titleMedium?.semiBold),
      const SizedBox(height: 8),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: percent,
                textAlign: TextAlign.center,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: '% aplicado'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: cupRate,
                textAlign: TextAlign.center,
                enabled: type == PaymentType.cup,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Tasa CUP'),
              ),
            ),
          ]),
        ),
      ),
    ]);
  }
}

class _ClientDropdown extends StatefulWidget {
  final ClientModel? selected;
  final ValueChanged<ClientModel> onChanged;
  const _ClientDropdown({required this.selected, required this.onChanged});

  @override
  State<_ClientDropdown> createState() => _ClientDropdownState();
}

class _ClientDropdownState extends State<_ClientDropdown> {
  List<ClientModel> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _items = await context.read<ClientService>().getAll();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<ClientModel>(
      value: () {
        if (_items.isEmpty) return null;
        if (widget.selected == null) return _items.first;
        final idx = _items.indexWhere((e) => e.id == widget.selected!.id);
        return idx >= 0 ? _items[idx] : _items.first;
      }(),
      items: _items
          .map((e) => DropdownMenuItem(
                value: e,
                child: Text(
                  e.shortName.isNotEmpty ? e.shortName : e.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ))
          .toList(),
      onChanged: (v) {
        if (v != null) widget.onChanged(v);
      },
      decoration: const InputDecoration(labelText: 'Cliente'),
    );
  }
}

class _RowsTable extends StatelessWidget {
  final List<PaymentRowModel> rows;
  final bool isCup;
  final ValueChanged<PaymentRowModel> onEdit;
  final ValueChanged<PaymentRowModel> onDuplicate;
  final ValueChanged<PaymentRowModel> onDelete;
  final double totalBase;
  final double totalPlus;
  final double? totalCup;
  const _RowsTable({required this.rows, required this.isCup, required this.onEdit, required this.onDuplicate, required this.onDelete, required this.totalBase, required this.totalPlus, required this.totalCup});

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      _TableHeader(isCup: isCup),
      const SizedBox(height: 6),
      ...rows.map((r) => _RowItem(row: r, isCup: isCup, onEdit: onEdit, onDuplicate: onDuplicate, onDelete: onDelete)),
      if (rows.isNotEmpty)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
          child: Row(children: [
            _cell('', flex: 2),
            _cell('', flex: 2),
            _cell('TOTAL GENERAL', flex: 1, isHeader: true),
            _cell('${Formatters.number(totalBase)} USD', flex: 1, isHeader: true),
            _cell('${Formatters.number(totalPlus)} USD', flex: 1, isHeader: true),
            if (isCup) _cell(totalCup != null ? Formatters.cup(totalCup!) : '-', flex: 1, isHeader: true),
            const Expanded(child: SizedBox()),
          ]),
        ),
      const SizedBox(height: 6),
      if (rows.isEmpty) const Text('No hay filas aún. Agrega la primera.'),
    ]);
  }
}

class _TableHeader extends StatelessWidget {
  final bool isCup;
  const _TableHeader({required this.isCup});
  @override
  Widget build(BuildContext context) {
    final titles = isCup
        ? ['Remitente', 'Beneficiario', 'País', 'Base (USD)', 'Monto + % (USD)', 'Resultado (CUP)', '']
        : ['Remitente', 'Beneficiario', 'País', 'Base (USD)', 'Monto + % (USD)', ''];
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(color: scheme.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(children: [
        _cell(titles[0], flex: 2, isHeader: true),
        _cell(titles[1], flex: 2, isHeader: true),
        _cell(titles[2], flex: 1, isHeader: true),
        _cell(titles[3], flex: 1, isHeader: true),
        _cell(titles[4], flex: 1, isHeader: true),
        if (isCup) _cell(titles[5], flex: 1, isHeader: true),
        _cell(titles.last, flex: 1, isHeader: true, alignEnd: true),
      ]),
    );
  }
}

class _RowItem extends StatelessWidget {
  final PaymentRowModel row;
  final bool isCup;
  final ValueChanged<PaymentRowModel> onEdit;
  final ValueChanged<PaymentRowModel> onDuplicate;
  final ValueChanged<PaymentRowModel> onDelete;
  const _RowItem({required this.row, required this.isCup, required this.onEdit, required this.onDuplicate, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.onSurfaceVariant.withValues(alpha: 0.25))),
      ),
      child: Row(children: [
        _cell(row.sender, flex: 2),
        _cell(row.receiver, flex: 2),
        _cell(row.country, flex: 1),
        _cell('${Formatters.number(row.baseAmountUsd)} USD', flex: 1),
        _cell('${Formatters.number(row.amountPlusPercentUsd)} USD', flex: 1),
        if (isCup) _cell(row.resultCup != null ? Formatters.cup(row.resultCup!) : '-', flex: 1),
        Expanded(
          child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            IconButton(onPressed: () => onEdit(row), icon: Icon(Icons.edit, color: scheme.primary), tooltip: 'Editar'),
            IconButton(onPressed: () => onDuplicate(row), icon: Icon(Icons.copy, color: scheme.onSurfaceVariant), tooltip: 'Duplicar'),
            IconButton(onPressed: () => onDelete(row), icon: Icon(Icons.delete, color: scheme.error)),
          ]),
        )
      ]),
    );
  }
}

Widget _cell(String text, {int flex = 1, bool isHeader = false, bool alignEnd = false}) {
  return Expanded(
    flex: flex,
    child: Align(
      alignment: alignEnd ? Alignment.centerRight : Alignment.centerLeft,
      child: Text(
        text,
        overflow: TextOverflow.ellipsis,
        style: isHeader ? const TextStyle(fontWeight: FontWeight.w600) : null,
      ),
    ),
  );
}

class _TotalsBanner extends StatelessWidget {
  final bool isCup;
  final double? totalCup;
  final double totalUsd;
  const _TotalsBanner({required this.isCup, required this.totalCup, required this.totalUsd});
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = isCup ? scheme.tertiary : scheme.primary;
    final headerBg = accent.withValues(alpha: 0.25);
    final valueBg = accent.withValues(alpha: 0.12);
    return Column(children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(color: headerBg, borderRadius: BorderRadius.circular(8)),
        child: Center(
          child: Text(
            isCup ? 'TOTAL FINAL EN CUP' : 'TOTAL FINAL EN USD',
            style: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.bold),
          ),
        ),
      ),
      const SizedBox(height: 6),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(color: valueBg, borderRadius: BorderRadius.circular(8)),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              isCup ? (totalCup != null ? Formatters.cup(totalCup!) : '-') : Formatters.usd(totalUsd),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 22),
            ),
          ),
        ),
      ),
    ]);
  }
}

class _NewPaymentImagePreviewPage extends StatelessWidget {
  final Uint8List imageBytes;
  final ClientModel client;
  final PaymentTableModel table;

  const _NewPaymentImagePreviewPage({
    required this.imageBytes,
    required this.client,
    required this.table,
  });

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    final fileName = ExportService().buildFileName(
      tableName: table.tableName,
      date: table.date,
      clientShortName: client.shortName,
      type: table.paymentType,
      ext: 'png',
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Vista previa Imagen'),
        backgroundColor: color.primaryContainer,
        actions: [
          IconButton(
            tooltip: 'Compartir',
            icon: const Icon(Icons.share),
            onPressed: () {
              Navigator.pop(context, true);
            },
          ),
        ],
      ),
      body: InteractiveViewer(
        panEnabled: true,
        minScale: 0.5,
        maxScale: 4.0,
        child: Center(
          child: Image.memory(
            imageBytes,
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }
}
