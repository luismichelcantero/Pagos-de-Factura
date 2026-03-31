import 'package:flutter/material.dart';
import 'theme.dart';
import 'nav.dart';
import 'package:provider/provider.dart';
import 'package:pago_de_facturas/services/local_storage_service.dart';
import 'package:pago_de_facturas/services/client_service.dart';
import 'package:pago_de_facturas/services/payment_table_service.dart';
import 'package:pago_de_facturas/services/partial_payment_service.dart';
import 'package:pago_de_facturas/services/advance_payment_service.dart';
import 'package:pago_de_facturas/services/client_ledger_service.dart';
import 'package:pago_de_facturas/services/payment_allocation_service.dart';
import 'package:pago_de_facturas/services/account_cycle_service.dart';
import 'package:pago_de_facturas/services/export_service.dart';
import 'package:pago_de_facturas/services/pin_lock_state.dart';
import 'package:pago_de_facturas/pages/pin_lock_page.dart';

/// Main entry point for the application
///
/// This sets up:
/// - go_router navigation
/// - Material 3 theming with light/dark modes
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = LocalStorageService();
  await storage.init();
  final clientService = ClientService(storage);
  final tableService = PaymentTableService(storage);
  final partialPaymentService = PartialPaymentService();
  final advancePaymentService = AdvancePaymentService(storage);
  final ledgerService = ClientLedgerService(storage);
  final allocationService = PaymentAllocationService(storage, tableService, ledgerService);
  final cycleService = AccountCycleService(ledgerService, tableService, storage);
  final exportService = ExportService();
  
  // Inyectar servicios necesarios
  tableService.setLedgerService(ledgerService);
  tableService.setPartialPaymentService(partialPaymentService);
  ledgerService.setAllocationService(allocationService);
  exportService.setTableService(tableService);
  
  // Cargar servicios
  await Future.wait([
    partialPaymentService.loadPayments(),
    advancePaymentService.loadAll(),
    ledgerService.loadAll(),
    allocationService.loadAll(),
    tableService.migrateTableNames(),
  ]);
  
  // Migrar datos antiguos al ledger
  await ledgerService.migrateOldData(
    tableService: tableService,
    partialPaymentService: partialPaymentService,
    advancePaymentService: advancePaymentService,
  );
  
  // Migrar pagos existentes a asignaciones
  await allocationService.migrateExistingPayments();
  
  runApp(MyApp(
    storage: storage,
    clientService: clientService,
    tableService: tableService,
    partialPaymentService: partialPaymentService,
    advancePaymentService: advancePaymentService,
    ledgerService: ledgerService,
    allocationService: allocationService,
    cycleService: cycleService,
    exportService: exportService,
  ));
}

class MyApp extends StatelessWidget {
  final LocalStorageService storage;
  final ClientService clientService;
  final PaymentTableService tableService;
  final PartialPaymentService partialPaymentService;
  final AdvancePaymentService advancePaymentService;
  final ClientLedgerService ledgerService;
  final PaymentAllocationService allocationService;
  final AccountCycleService cycleService;
  final ExportService exportService;
  const MyApp({
    super.key,
    required this.storage,
    required this.clientService,
    required this.tableService,
    required this.partialPaymentService,
    required this.advancePaymentService,
    required this.ledgerService,
    required this.allocationService,
    required this.cycleService,
    required this.exportService,
  });

  @override
  Widget build(BuildContext context) {
    // As you extend the app, use MultiProvider to wrap the app
    // and provide state to all widgets
    // Example:
    // return MultiProvider(
    //   providers: [
    //     ChangeNotifierProvider(create: (_) => ExampleProvider()),
    //   ],
    //   child: MaterialApp.router(
    //     title: 'Dreamflow Starter',
    //     debugShowCheckedModeBanner: false,
    //     routerConfig: AppRouter.router,
    //   ),
    // );
    return MultiProvider(
      providers: [
        Provider<LocalStorageService>.value(value: storage),
        Provider<ClientService>.value(value: clientService),
        Provider<PaymentTableService>.value(value: tableService),
        Provider<ExportService>.value(value: exportService),
        ChangeNotifierProvider<PartialPaymentService>.value(value: partialPaymentService),
        ChangeNotifierProvider<AdvancePaymentService>.value(value: advancePaymentService),
        ChangeNotifierProvider<ClientLedgerService>.value(value: ledgerService),
        ChangeNotifierProvider<PaymentAllocationService>.value(value: allocationService),
        ChangeNotifierProvider<AccountCycleService>.value(value: cycleService),
        ChangeNotifierProvider<PinLockState>(create: (_) => PinLockState(storage)..init()),
      ],
      child: MaterialApp.router(
        title: 'Pagos de Factura',
        debugShowCheckedModeBanner: false,
        theme: lightTheme,
        darkTheme: darkTheme,
        themeMode: ThemeMode.system,
        routerConfig: AppRouter.router,
        builder: (context, child) => PinLockOverlay(child: child),
      ),
    );
  }
}
