import 'package:flutter/foundation.dart';
import 'package:pago_de_facturas/main.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pago_de_facturas/pages/dashboard_page.dart';
import 'package:pago_de_facturas/pages/clients_page.dart';
import 'package:pago_de_facturas/pages/client_form_page.dart';
import 'package:pago_de_facturas/pages/table_wizard_page.dart';
import 'package:pago_de_facturas/pages/history_page.dart';
import 'package:pago_de_facturas/pages/settings_page.dart';
import 'package:pago_de_facturas/pages/account_management_page.dart';
import 'package:pago_de_facturas/pages/client_ledger_page.dart';
import 'package:pago_de_facturas/pages/client_abono_page.dart';
import 'package:pago_de_facturas/pages/help_page.dart';
import 'package:pago_de_facturas/pages/about_page.dart';


/// GoRouter configuration for app navigation
///
/// This uses go_router for declarative routing, which provides:
/// - Type-safe navigation
/// - Deep linking support (web URLs, app links)
/// - Easy route parameters
/// - Navigation guards and redirects
///
/// To add a new route:
/// 1. Add a route constant to AppRoutes below
/// 2. Add a GoRoute to the routes list
/// 3. Navigate using context.go() or context.push()
/// 4. Use context.pop() to go back.
class AppRouter {
  static final GoRouter router = GoRouter(
    initialLocation: AppRoutes.dashboard,
    routes: [
      GoRoute(
        path: AppRoutes.dashboard,
        name: 'dashboard',
        pageBuilder: (context, state) => const NoTransitionPage(child: DashboardPage()),
      ),
      GoRoute(
        path: AppRoutes.clients,
        name: 'clients',
        pageBuilder: (context, state) => const NoTransitionPage(child: ClientsPage()),
      ),
      GoRoute(
        path: AppRoutes.clientForm,
        name: 'clientForm',
        pageBuilder: (context, state) {
          final id = state.uri.queryParameters['id'];
          return NoTransitionPage(child: ClientFormPage(clientId: id));
        },
      ),
      GoRoute(
        path: AppRoutes.tableNew,
        name: 'tableNew',
        pageBuilder: (context, state) {
          final clientId = state.uri.queryParameters['clientId'];
          final tableId = state.uri.queryParameters['tableId'];
          
          return NoTransitionPage(
            key: state.pageKey,
            child: TableWizardPage(
              key: ValueKey('table-wizard-${tableId ?? 'new'}-${clientId ?? 'none'}'),
              presetClientId: clientId,
              tableId: tableId,
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.history,
        name: 'history',
        pageBuilder: (context, state) => const NoTransitionPage(child: HistoryPage()),
      ),
      GoRoute(
        path: AppRoutes.settings,
        name: 'settings',
        pageBuilder: (context, state) => const NoTransitionPage(child: SettingsPage()),
      ),
      GoRoute(
        path: AppRoutes.accountManagement,
        name: 'accountManagement',
        pageBuilder: (context, state) {
          final clientId = state.uri.queryParameters['clientId'];
          return NoTransitionPage(child: AccountManagementPage(clientId: clientId));
        },
      ),
      GoRoute(
        path: AppRoutes.clientLedger,
        name: 'clientLedger',
        pageBuilder: (context, state) {
          final clientId = state.uri.queryParameters['clientId'];
          if (clientId == null) {
            throw Exception('clientId is required for client ledger');
          }
          return NoTransitionPage(child: ClientLedgerPage(clientId: clientId));
        },
      ),
      GoRoute(
        path: AppRoutes.clientAbono,
        name: 'clientAbono',
        pageBuilder: (context, state) {
          final clientId = state.uri.queryParameters['clientId'];
          if (clientId == null) {
            throw Exception('clientId is required for client abono');
          }
          return NoTransitionPage(child: ClientAbonoPage(clientId: clientId));
        },
      ),
      GoRoute(
        path: AppRoutes.help,
        name: 'help',
        pageBuilder: (context, state) => const NoTransitionPage(child: HelpPage()),
      ),
      GoRoute(
        path: AppRoutes.about,
        name: 'about',
        pageBuilder: (context, state) => const NoTransitionPage(child: AboutPage()),
      ),
    ],
  );
}

/// Route path constants
/// Use these instead of hard-coding route strings
class AppRoutes {
  static const String dashboard = '/';
  static const String clients = '/clients';
  static const String clientForm = '/clients/form';
  static const String tableNew = '/tables/new';
  static const String history = '/history';
  static const String settings = '/settings';
  static const String accountManagement = '/account-management';
  static const String clientLedger = '/client-ledger';
  static const String clientAbono = '/client-abono';
  static const String help = '/help';
  static const String about = '/about';
}
