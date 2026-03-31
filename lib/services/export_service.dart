import 'dart:io';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pago_de_facturas/models/account_cycle.dart';
import 'package:pago_de_facturas/models/advance_payment.dart';
import 'package:pago_de_facturas/models/client.dart';
import 'package:pago_de_facturas/models/client_ledger_entry.dart';
import 'package:pago_de_facturas/models/partial_payment.dart';
import 'package:pago_de_facturas/models/payment_row.dart';
import 'package:pago_de_facturas/models/payment_table.dart';
import 'package:pago_de_facturas/services/payment_table_service.dart';
import 'package:pago_de_facturas/utils/formatting.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:image/image.dart' as img;

class ExportService {
  PaymentTableService? _tableService;

  void setTableService(PaymentTableService service) {
    _tableService = service;
  }

  static const PdfColor _primary = PdfColors.blue800;
  static const PdfColor _primaryDark = PdfColors.blue900;
  static const PdfColor _primaryLight = PdfColors.blue100;
  static const PdfColor _primaryPanel = PdfColors.blue50;

  static const PdfColor _successDark = PdfColors.green800;
  static const PdfColor _successText = PdfColors.green900;
  static const PdfColor _successLight = PdfColors.green100;
  static const PdfColor _successPanel = PdfColors.green300;

  static const PdfColor _dangerText = PdfColors.red900;
  static const PdfColor _dangerLight = PdfColors.red100;
  static const PdfColor _dangerPanel = PdfColors.red300;

  static const PdfColor _infoText = PdfColors.cyan900;
  static const PdfColor _infoLight = PdfColors.cyan100;
  static const PdfColor _infoPanel = PdfColors.cyan300;

  static const PdfColor _border = PdfColors.grey500;
  static const PdfColor _muted = PdfColors.grey700;

  String _formatCurrency(String currency, double amount) {
    return currency == 'USD' ? Formatters.usd(amount) : Formatters.cup(amount);
  }

  String _statusLabel(double balance) {
    if (balance.abs() < 0.0001) return 'SALDO LIQUIDADO';
    return balance > 0 ? 'SALDO PENDIENTE' : 'DEUDA PENDIENTE';
  }

  PdfColor _statusBannerColor(double balance) => PdfColors.grey700;

  PdfColor _statusPanelFill(double balance) {
    if (balance.abs() < 0.0001) return _successPanel;
    return balance > 0 ? _dangerPanel : _infoPanel;
  }

  PdfColor _statusTextColor(double balance) {
    if (balance.abs() < 0.0001) return _successText;
    return balance > 0 ? _dangerText : _infoText;
  }

  PdfColor _summarySaldoFill(double balance) {
    if (balance.abs() < 0.0001) return _successLight;
    return balance > 0 ? _dangerLight : _infoLight;
  }

  PdfColor _summarySaldoText(double balance) {
    if (balance.abs() < 0.0001) return _successText;
    return balance > 0 ? _dangerText : _infoText;
  }

  double _calculateWirePendiente(double diferenciaCup, double cupRate, double percentApplied) {
    if (cupRate <= 0) return 0;
    final percentMultiplier = 1 + (percentApplied / 100);
    if (percentMultiplier <= 0) return 0;
    return diferenciaCup / cupRate / percentMultiplier;
  }

  String buildFileName({
    required String tableName,
    required DateTime date,
    required String clientShortName,
    required PaymentType type,
    required String ext,
  }) {
    final dateStr = Formatters.date(date).replaceAll('/', '-');
    final typeStr = type == PaymentType.cup ? 'CUP' : 'USD';
    return '${tableName}_${dateStr}_${clientShortName}_${typeStr}.$ext'
        .replaceAll(' ', '_');
  }

  Future<Uint8List> buildPdf({
    required ClientModel client,
    required PaymentTableModel table,
    required List<PaymentRowModel> rows,
  }) async {
    final fontRegular = await PdfGoogleFonts.robotoRegular();
    final fontBold = await PdfGoogleFonts.robotoBold();
    final theme = pw.ThemeData.withFont(base: fontRegular, bold: fontBold);

    final pdf = pw.Document();
    final isCup = table.paymentType == PaymentType.cup;
    final percentStr = Formatters.number(table.percentApplied);

    final headers = isCup
        ? <String>[
            'Remitente',
            'Beneficiario',
            'País',
            'Monto Base (USD)',
            'Monto + $percentStr% (USD)',
            'Resultado × ${Formatters.number(table.cupRateApplied ?? 0)}',
          ]
        : <String>[
            'Remitente',
            'Beneficiario',
            'País',
            'Monto Base (USD)',
            'Monto + $percentStr% (USD)',
          ];

    final dataRows = rows
        .map(
          (r) => isCup
              ? <String>[
                  r.sender,
                  r.receiver,
                  r.country,
                  '${Formatters.number(r.baseAmountUsd)} USD',
                  '${Formatters.number(r.amountPlusPercentUsd)} USD',
                  r.resultCup != null ? Formatters.cup(r.resultCup!) : '',
                ]
              : <String>[
                  r.sender,
                  r.receiver,
                  r.country,
                  '${Formatters.number(r.baseAmountUsd)} USD',
                  '${Formatters.number(r.amountPlusPercentUsd)} USD',
                ],
        )
        .toList();

    final totalRow = isCup
        ? <String>[
            '',
            '',
            'TOTAL GENERAL',
            '${Formatters.number(table.totalBaseUsd)} USD',
            '${Formatters.number(table.totalPlusPercentUsd)} USD',
            Formatters.cup(table.totalFinalCup ?? 0),
          ]
        : <String>[
            '',
            '',
            'TOTAL GENERAL',
            '${Formatters.number(table.totalBaseUsd)} USD',
            '${Formatters.number(table.totalPlusPercentUsd)} USD',
          ];

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        build: (context) {
          return pw.Theme(
            data: theme,
            child: pw.Container(
            width: double.infinity,
            height: double.infinity,
            color: PdfColors.white,
            child: pw.Column(
              children: [
                pw.SizedBox(height: 8),
                pw.Center(
                  child: pw.Text(
                    table.tableName,
                    style: pw.TextStyle(
                      fontSize: 13,
                      fontWeight: pw.FontWeight.bold,
                      color: _primary,
                    ),
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Center(
                  child: pw.Text(
                    'Fecha: ${Formatters.date(table.date)}',
                    style: pw.TextStyle(
                      fontSize: 10,
                      color: PdfColors.grey700,
                    ),
                  ),
                ),
                pw.SizedBox(height: 12),
                pw.Table(
                  border: pw.TableBorder.all(color: _border, width: 1),
                  columnWidths: {
                    0: const pw.FlexColumnWidth(2),
                    1: const pw.FlexColumnWidth(2),
                    2: const pw.FlexColumnWidth(1.2),
                    3: const pw.FlexColumnWidth(1.5),
                    4: const pw.FlexColumnWidth(1.5),
                    if (isCup) 5: const pw.FlexColumnWidth(1.8),
                  },
                  children: [
                    pw.TableRow(
                      decoration: const pw.BoxDecoration(color: PdfColors.blue),
                      children: headers
                          .map(
                            (h) => pw.Padding(
                              padding: const pw.EdgeInsets.symmetric(
                                vertical: 8,
                                horizontal: 6,
                              ),
                              child: pw.Text(
                                h,
                                style: pw.TextStyle(
                                  color: PdfColors.white,
                                  fontWeight: pw.FontWeight.bold,
                                  fontSize: 9,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                    ...dataRows.map(
                      (row) => pw.TableRow(
                        children: row
                            .map(
                              (cell) => pw.Padding(
                                padding: const pw.EdgeInsets.symmetric(
                                  vertical: 6,
                                  horizontal: 6,
                                ),
                                child: pw.Text(
                                  cell,
                                  style: pw.TextStyle(fontSize: 9),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                    pw.TableRow(
                      decoration: const pw.BoxDecoration(
                        color: PdfColors.grey200,
                      ),
                      children: totalRow
                          .map(
                            (cell) => pw.Padding(
                              padding: const pw.EdgeInsets.symmetric(
                                vertical: 8,
                                horizontal: 6,
                              ),
                              child: pw.Text(
                                cell,
                                style: pw.TextStyle(
                                  fontWeight: pw.FontWeight.bold,
                                  fontSize: 9,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
                pw.SizedBox(height: 16),
                if (isCup)
                  pw.Container(
                    width: double.infinity,
                    padding: const pw.EdgeInsets.symmetric(vertical: 14),
                    decoration: pw.BoxDecoration(
                      color: _successDark,
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Center(
                      child: pw.Text(
                        'TOTAL FINAL EN CUP',
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                if (isCup) pw.SizedBox(height: 6),
                if (isCup)
                  pw.Container(
                    width: double.infinity,
                    padding: const pw.EdgeInsets.symmetric(vertical: 18),
                    decoration: pw.BoxDecoration(
                      color: _successPanel,
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Center(
                      child: pw.Text(
                        Formatters.cup(table.totalFinalCup ?? 0),
                        style: pw.TextStyle(
                          color: _successText,
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 22,
                        ),
                      ),
                    ),
                  ),
                if (!isCup)
                  pw.Container(
                    width: double.infinity,
                    padding: const pw.EdgeInsets.symmetric(vertical: 14),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.blue,
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Center(
                      child: pw.Text(
                        'TOTAL FINAL EN USD',
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                if (!isCup) pw.SizedBox(height: 6),
                if (!isCup)
                  pw.Container(
                    width: double.infinity,
                    padding: const pw.EdgeInsets.symmetric(vertical: 18),
                    decoration: pw.BoxDecoration(
                      color: _primaryLight,
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Center(
                      child: pw.Text(
                        Formatters.usd(table.totalPlusPercentUsd),
                        style: pw.TextStyle(
                          color: _primaryDark,
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 22,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            ),
          );
        },
      ),
    );

    return pdf.save();
  }

  Future<Uint8List> buildAbonosPdf({
    required ClientModel client,
    required PaymentTableModel table,
    required List<PartialPayment> abonos,
  }) async {
    final fontRegular = await PdfGoogleFonts.robotoRegular();
    final fontBold = await PdfGoogleFonts.robotoBold();
    final theme = pw.ThemeData.withFont(base: fontRegular, bold: fontBold);

    final pdf = pw.Document();

    final groupedByDate = <String, List<PartialPayment>>{};
    for (final abono in abonos) {
      final dateKey = Formatters.date(abono.date);
      groupedByDate.putIfAbsent(dateKey, () => []);
      groupedByDate[dateKey]!.add(abono);
    }

    final sortedDates = groupedByDate.keys.toList()
      ..sort((a, b) {
        final dateA = DateFormat('dd/MM/yyyy').parse(a);
        final dateB = DateFormat('dd/MM/yyyy').parse(b);
        return dateA.compareTo(dateB);
      });

    final currency = table.paymentType == PaymentType.cup ? 'CUP ' : 'USD ';
    final totalPagado = abonos.fold<double>(0.0, (sum, a) => sum + a.amount);
    final totalTabla = table.paymentType == PaymentType.cup
        ? (table.totalFinalCup ?? 0.0)
        : (table.totalFinalUsd ?? table.totalPlusPercentUsd);
    final saldoPendiente = totalTabla - totalPagado;

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (context) {
          return pw.Theme(
            data: theme,
            child: pw.Container(
            width: double.infinity,
            height: double.infinity,
            color: PdfColors.white,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Center(
                  child: pw.Text(
                    'Detalle de pagos - ${client.shortName}',
                    style: pw.TextStyle(
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                      color: _primaryDark,
                    ),
                  ),
                ),
                pw.SizedBox(height: 20),
                pw.Table(
                  border: pw.TableBorder.all(color: _border, width: 1),
                  columnWidths: {
                    0: const pw.FlexColumnWidth(2),
                    1: const pw.FlexColumnWidth(3),
                  },
                  children: [
                    pw.TableRow(
                      decoration: const pw.BoxDecoration(
                        color: PdfColors.grey300,
                      ),
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(8),
                          child: pw.Text(
                            'Fecha',
                            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(8),
                          child: pw.Text(
                            'Monto recibido',
                            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                            textAlign: pw.TextAlign.right,
                          ),
                        ),
                      ],
                    ),
                    ...sortedDates.expand((dateKey) {
                      final abonosForDate = groupedByDate[dateKey]!;
                      final rows = <pw.TableRow>[];

                      for (final abono in abonosForDate) {
                        rows.add(
                          pw.TableRow(
                            children: [
                              pw.Padding(
                                padding: const pw.EdgeInsets.all(8),
                                child: pw.Text(dateKey),
                              ),
                              pw.Padding(
                                padding: const pw.EdgeInsets.all(8),
                                child: pw.Text(
                                  '$currency${Formatters.number(abono.amount)}',
                                  textAlign: pw.TextAlign.right,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      if (abonosForDate.length > 1) {
                        final subtotal = abonosForDate.fold<double>(
                          0.0,
                          (sum, a) => sum + a.amount,
                        );
                        rows.add(
                          pw.TableRow(
                            decoration: const pw.BoxDecoration(
                              color: PdfColors.grey200,
                            ),
                            children: [
                              pw.Padding(
                                padding: const pw.EdgeInsets.all(8),
                                child: pw.Text(
                                  'Subtotal $dateKey',
                                  style: pw.TextStyle(
                                    fontWeight: pw.FontWeight.bold,
                                  ),
                                ),
                              ),
                              pw.Padding(
                                padding: const pw.EdgeInsets.all(8),
                                child: pw.Text(
                                  '$currency${Formatters.number(subtotal)}',
                                  style: pw.TextStyle(
                                    fontWeight: pw.FontWeight.bold,
                                  ),
                                  textAlign: pw.TextAlign.right,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      return rows;
                    }),
                    pw.TableRow(
                      decoration: const pw.BoxDecoration(
                        color: PdfColors.grey400,
                      ),
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(12),
                          child: pw.Text(
                            'TOTAL GENERAL',
                            style: pw.TextStyle(
                              fontWeight: pw.FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(12),
                          child: pw.Text(
                            '$currency${Formatters.number(totalPagado)}',
                            style: pw.TextStyle(
                              fontWeight: pw.FontWeight.bold,
                              fontSize: 12,
                            ),
                            textAlign: pw.TextAlign.right,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                pw.SizedBox(height: 24),
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.symmetric(vertical: 14),
                  decoration: pw.BoxDecoration(
                    color: _statusBannerColor(saldoPendiente),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Center(
                    child: pw.Text(
                      _statusLabel(saldoPendiente),
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
                pw.SizedBox(height: 8),
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.symmetric(vertical: 24),
                  decoration: pw.BoxDecoration(
                    color: _statusPanelFill(saldoPendiente),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Center(
                    child: pw.Text(
                      '$currency${Formatters.number(saldoPendiente.abs())}',
                      style: pw.TextStyle(
                        color: _statusTextColor(saldoPendiente),
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 28,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            ),
          );
        },
      ),
    );

    return pdf.save();
  }

  Future<Uint8List> buildSaldoMovementsPdf({
    required ClientModel client,
    required List<AdvancePayment> advancePayments,
    required List<SaldoUsage> saldoUsages,
    required double currentBalance,
  }) async {
    final fontRegular = await PdfGoogleFonts.robotoRegular();
    final fontBold = await PdfGoogleFonts.robotoBold();
    final theme = pw.ThemeData.withFont(base: fontRegular, bold: fontBold);

    final pdf = pw.Document();

    final movements = <Map<String, dynamic>>[];

    for (final payment in advancePayments) {
      movements.add({
        'date': payment.date,
        'amount': payment.amount,
        'notes': payment.notes ?? 'Pago adelantado',
      });
    }

    for (final usage in saldoUsages) {
      movements.add({
        'date': usage.date,
        'amount': -usage.amountUsed,
        'notes': 'Aplicado a tabla',
      });
    }

    movements.sort((a, b) {
      final dateA = a['date'] as DateTime;
      final dateB = b['date'] as DateTime;
      return dateA.compareTo(dateB);
    });

    final groupedByDate = <String, List<Map<String, dynamic>>>{};
    for (final movement in movements) {
      final dateKey = Formatters.date(movement['date'] as DateTime);
      groupedByDate.putIfAbsent(dateKey, () => []);
      groupedByDate[dateKey]!.add(movement);
    }

    final sortedDates = groupedByDate.keys.toList()
      ..sort((a, b) {
        final dateA = DateFormat('dd/MM/yyyy').parse(a);
        final dateB = DateFormat('dd/MM/yyyy').parse(b);
        return dateA.compareTo(dateB);
      });

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (context) {
          return pw.Theme(
            data: theme,
            child: pw.Container(
            width: double.infinity,
            height: double.infinity,
            color: PdfColors.white,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Center(
                  child: pw.Text(
                    'Movimientos de Saldo - ${client.shortName}',
                    style: pw.TextStyle(
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                      color: _primaryDark,
                    ),
                  ),
                ),
                pw.SizedBox(height: 20),
                pw.Table(
                  border: pw.TableBorder.all(color: _border, width: 1),
                  columnWidths: {
                    0: const pw.FlexColumnWidth(2),
                    1: const pw.FlexColumnWidth(3),
                    2: const pw.FlexColumnWidth(2),
                  },
                  children: [
                    pw.TableRow(
                      decoration: const pw.BoxDecoration(
                        color: PdfColors.grey300,
                      ),
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(8),
                          child: pw.Text(
                            'Fecha',
                            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(8),
                          child: pw.Text(
                            'Descripción',
                            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(8),
                          child: pw.Text(
                            'Monto',
                            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                            textAlign: pw.TextAlign.right,
                          ),
                        ),
                      ],
                    ),
                    ...sortedDates.expand((dateKey) {
                      final movementsForDate = groupedByDate[dateKey]!;
                      final rows = <pw.TableRow>[];

                      for (final movement in movementsForDate) {
                        final amount = movement['amount'] as double;
                        final isPositive = amount > 0;

                        rows.add(
                          pw.TableRow(
                            children: [
                              pw.Padding(
                                padding: const pw.EdgeInsets.all(8),
                                child: pw.Text(dateKey),
                              ),
                              pw.Padding(
                                padding: const pw.EdgeInsets.all(8),
                                child: pw.Text(movement['notes'] as String),
                              ),
                              pw.Padding(
                                padding: const pw.EdgeInsets.all(8),
                                child: pw.Text(
                                  '${isPositive ? '+' : ''}${Formatters.number(amount)}',
                                  textAlign: pw.TextAlign.right,
                                  style: pw.TextStyle(
                                    color: isPositive
                                        ? PdfColors.green700
                                        : PdfColors.red700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      if (movementsForDate.length > 1) {
                        final subtotal = movementsForDate.fold<double>(
                          0.0,
                          (sum, m) => sum + (m['amount'] as double),
                        );
                        rows.add(
                          pw.TableRow(
                            decoration: const pw.BoxDecoration(
                              color: PdfColors.grey200,
                            ),
                            children: [
                              pw.Padding(
                                padding: const pw.EdgeInsets.all(8),
                                child: pw.Text(
                                  'Subtotal $dateKey',
                                  style: pw.TextStyle(
                                    fontWeight: pw.FontWeight.bold,
                                  ),
                                ),
                              ),
                              pw.Padding(
                                padding: const pw.EdgeInsets.all(8),
                                child: pw.Text(''),
                              ),
                              pw.Padding(
                                padding: const pw.EdgeInsets.all(8),
                                child: pw.Text(
                                  Formatters.number(subtotal),
                                  style: pw.TextStyle(
                                    fontWeight: pw.FontWeight.bold,
                                  ),
                                  textAlign: pw.TextAlign.right,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      return rows;
                    }),
                    pw.TableRow(
                      decoration: const pw.BoxDecoration(
                        color: PdfColors.grey400,
                      ),
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(12),
                          child: pw.Text(
                            'SALDO ACTUAL',
                            style: pw.TextStyle(
                              fontWeight: pw.FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(12),
                          child: pw.Text(''),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(12),
                          child: pw.Text(
                            Formatters.number(currentBalance),
                            style: pw.TextStyle(
                              fontWeight: pw.FontWeight.bold,
                              fontSize: 12,
                              color: currentBalance >= 0
                                  ? PdfColors.green700
                                  : PdfColors.red700,
                            ),
                            textAlign: pw.TextAlign.right,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            ),
          );
        },
      ),
    );

    return pdf.save();
  }

  Future<Uint8List> buildEstadoCuentaPdf({
    required ClientModel client,
    required PaymentTableModel table,
    required List<PaymentRowModel> rows,
    required List<PartialPayment> abonos,
  }) async {
    final fontRegular = await PdfGoogleFonts.robotoRegular();
    final fontBold = await PdfGoogleFonts.robotoBold();
    final theme = pw.ThemeData.withFont(base: fontRegular, bold: fontBold);

    final pdf = pw.Document();

    final isCup = table.paymentType == PaymentType.cup;
    final currency = isCup ? 'CUP' : 'USD';
    final totalTabla = isCup
        ? (table.totalFinalCup ?? 0.0)
        : (table.totalFinalUsd ?? table.totalPlusPercentUsd);
    final totalAbonado = abonos.fold<double>(0.0, (sum, a) => sum + a.amount);
    final saldoPendiente = totalTabla - totalAbonado;

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(20),
        build: (context) {
          return pw.Theme(
            data: theme,
            child: pw.Container(
            width: double.infinity,
            height: double.infinity,
            color: PdfColors.white,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Center(
                  child: pw.Text(
                    'Estado de Cuenta - ${client.shortName}',
                    style: pw.TextStyle(
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                      color: _primary,
                    ),
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Center(
                  child: pw.Text(
                    '${table.tableName} | ${Formatters.date(table.date)}',
                    style: pw.TextStyle(
                      fontSize: 10,
                      color: PdfColors.grey700,
                    ),
                  ),
                ),
                pw.SizedBox(height: 14),
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      flex: 6,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'Pagos',
                            style: pw.TextStyle(
                              fontSize: 15,
                              fontWeight: pw.FontWeight.bold,
                              color: _primary,
                            ),
                          ),
                          pw.SizedBox(height: 8),
                          pw.Table(
                            border: pw.TableBorder.all(
                              color: _border,
                              width: 0.8,
                            ),
                            columnWidths: isCup
                                ? {
                                    0: const pw.FlexColumnWidth(2.6),
                                    1: const pw.FlexColumnWidth(1.55),
                                    2: const pw.FlexColumnWidth(1.55),
                                    3: const pw.FlexColumnWidth(1.55),
                                  }
                                : {
                                    0: const pw.FlexColumnWidth(2.8),
                                    1: const pw.FlexColumnWidth(1.8),
                                    2: const pw.FlexColumnWidth(1.8),
                                  },
                            children: [
                              pw.TableRow(
                                decoration: const pw.BoxDecoration(
                                  color: PdfColors.blue,
                                ),
                                children: [
                                  _buildPdfTableCell(
                                    'Beneficiario',
                                    isHeader: true,
                                    color: PdfColors.white,
                                    fontSize: 8.5,
                                  ),
                                  _buildPdfTableCell(
                                    'Monto Base',
                                    isHeader: true,
                                    color: PdfColors.white,
                                    fontSize: 8.5,
                                    textAlign: pw.TextAlign.right,
                                  ),
                                  _buildPdfTableCell(
                                    'Monto Base + ${Formatters.number(table.percentApplied)}%',
                                    isHeader: true,
                                    color: PdfColors.white,
                                    fontSize: 8.5,
                                    textAlign: pw.TextAlign.right,
                                  ),
                                  if (isCup)
                                    _buildPdfTableCell(
                                      'Resultado × ${Formatters.number(table.cupRateApplied ?? 0)} (CUP)',
                                      isHeader: true,
                                      color: PdfColors.white,
                                      fontSize: 8.5,
                                      textAlign: pw.TextAlign.right,
                                    ),
                                ],
                              ),
                              ...rows.map(
                                (r) => pw.TableRow(
                                  children: [
                                    _buildPdfTableCell(
                                      r.receiver,
                                      fontSize: 8,
                                    ),
                                    _buildPdfTableCell(
                                      '${Formatters.number(r.baseAmountUsd)} USD',
                                      fontSize: 8,
                                      textAlign: pw.TextAlign.right,
                                    ),
                                    _buildPdfTableCell(
                                      '${Formatters.number(r.amountPlusPercentUsd)} USD',
                                      fontSize: 8,
                                      textAlign: pw.TextAlign.right,
                                    ),
                                    if (isCup)
                                      _buildPdfTableCell(
                                        '${Formatters.number(r.resultCup ?? 0.0)} CUP',
                                        fontSize: 8,
                                        textAlign: pw.TextAlign.right,
                                      ),
                                  ],
                                ),
                              ),
                              pw.TableRow(
                                decoration: const pw.BoxDecoration(
                                  color: PdfColors.grey200,
                                ),
                                children: [
                                  _buildPdfTableCell(
                                    'TOTAL',
                                    isHeader: true,
                                    fontSize: 8.5,
                                  ),
                                  _buildPdfTableCell(
                                    '${Formatters.number(table.totalBaseUsd)} USD',
                                    isHeader: true,
                                    fontSize: 8.5,
                                    textAlign: pw.TextAlign.right,
                                  ),
                                  _buildPdfTableCell(
                                    '${Formatters.number(table.totalPlusPercentUsd)} USD',
                                    isHeader: true,
                                    fontSize: 8.5,
                                    textAlign: pw.TextAlign.right,
                                  ),
                                  if (isCup)
                                    _buildPdfTableCell(
                                      '${Formatters.number(table.totalFinalCup ?? 0.0)} CUP',
                                      isHeader: true,
                                      fontSize: 8.5,
                                      textAlign: pw.TextAlign.right,
                                    ),
                                ],
                              ),
                            ],
                          ),
                          if (isCup) pw.SizedBox(height: 10),
                          if (isCup)
                            pw.Container(
                              padding: const pw.EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: pw.BoxDecoration(
                                color: _primaryLight,
                                borderRadius: pw.BorderRadius.circular(4),
                              ),
                              child: pw.Row(
                                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                                children: [
                                  pw.Text(
                                    'TOTAL GENERAL BASE',
                                    style: pw.TextStyle(
                                      fontSize: 9,
                                      fontWeight: pw.FontWeight.bold,
                                      color: _primaryDark,
                                    ),
                                  ),
                                  pw.Text(
                                    '${Formatters.number(table.totalBaseUsd)} USD',
                                    style: pw.TextStyle(
                                      fontSize: 9,
                                      fontWeight: pw.FontWeight.bold,
                                      color: _primaryDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (isCup) pw.SizedBox(height: 4),
                          if (isCup)
                            pw.Container(
                              padding: const pw.EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: pw.BoxDecoration(
                                color: PdfColors.grey200,
                                borderRadius: pw.BorderRadius.circular(4),
                              ),
                              child: pw.Row(
                                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                                children: [
                                  pw.Text(
                                    'TOTAL GENERAL',
                                    style: pw.TextStyle(
                                      fontSize: 9,
                                      fontWeight: pw.FontWeight.bold,
                                    ),
                                  ),
                                  pw.Text(
                                    '${Formatters.number(table.totalFinalCup ?? 0.0)} CUP',
                                    style: pw.TextStyle(
                                      fontSize: 9,
                                      fontWeight: pw.FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 20),
                    pw.Expanded(
                      flex: 4,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'Abonos',
                            style: pw.TextStyle(
                              fontSize: 15,
                              fontWeight: pw.FontWeight.bold,
                              color: _successDark,
                            ),
                          ),
                          pw.SizedBox(height: 8),
                          pw.Table(
                            border: pw.TableBorder.all(
                              color: _border,
                              width: 0.8,
                            ),
                            columnWidths: {
                              0: const pw.FlexColumnWidth(2),
                              1: const pw.FlexColumnWidth(2),
                            },
                            children: [
                              pw.TableRow(
                                decoration: const pw.BoxDecoration(
                                  color: PdfColors.green100,
                                ),
                                children: [
                                  _buildPdfTableCell(
                                    'Fecha',
                                    isHeader: true,
                                    fontSize: 8.5,
                                  ),
                                  _buildPdfTableCell(
                                    'Monto',
                                    isHeader: true,
                                    fontSize: 8.5,
                                    textAlign: pw.TextAlign.right,
                                  ),
                                ],
                              ),
                              ...abonos.map(
                                (a) => pw.TableRow(
                                  children: [
                                    _buildPdfTableCell(
                                      Formatters.date(a.date),
                                      fontSize: 8,
                                    ),
                                    _buildPdfTableCell(
                                      '$currency${Formatters.number(a.amount)}',
                                      fontSize: 8,
                                      textAlign: pw.TextAlign.right,
                                    ),
                                  ],
                                ),
                              ),
                              pw.TableRow(
                                decoration: const pw.BoxDecoration(
                                  color: PdfColors.grey200,
                                ),
                                children: [
                                  _buildPdfTableCell(
                                    'TOTAL',
                                    isHeader: true,
                                    fontSize: 8.5,
                                  ),
                                  _buildPdfTableCell(
                                    '$currency${Formatters.number(totalAbonado)}',
                                    isHeader: true,
                                    fontSize: 8.5,
                                    textAlign: pw.TextAlign.right,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                pw.Spacer(),
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(18),
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromHex('#DCEAF6'),
                    border: pw.Border.all(color: PdfColors.blue700, width: 2),
                    borderRadius: pw.BorderRadius.circular(10),
                  ),
                  child: pw.Column(
                    children: [
                      pw.Text(
                        'CÁLCULO DEL SALDO',
                        style: pw.TextStyle(
                          fontSize: 13,
                          fontWeight: pw.FontWeight.bold,
                          color: _primary,
                        ),
                      ),
                      pw.SizedBox(height: 14),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.center,
                        crossAxisAlignment: pw.CrossAxisAlignment.center,
                        children: [
                          _buildSummaryBox(
                            title: 'Total Pagos',
                            value: '$currency${Formatters.number(totalTabla)}',
                            bg: _primaryLight,
                            textColor: _primaryDark,
                          ),
                          pw.SizedBox(width: 16),
                          pw.Text(
                            '-',
                            style: pw.TextStyle(
                              fontSize: 24,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.grey700,
                            ),
                          ),
                          pw.SizedBox(width: 16),
                          _buildSummaryBox(
                            title: 'Total Abonos',
                            value: '$currency${Formatters.number(totalAbonado)}',
                            bg: _successLight,
                            textColor: _successText,
                          ),
                          pw.SizedBox(width: 16),
                          pw.Text(
                            '=',
                            style: pw.TextStyle(
                              fontSize: 24,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.grey700,
                            ),
                          ),
                          pw.SizedBox(width: 16),
                          _buildSummaryBox(
                            title: 'Saldo',
                            value: '$currency${Formatters.number(saldoPendiente)}',
                            bg: _summarySaldoFill(saldoPendiente),
                            textColor: _summarySaldoText(saldoPendiente),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 12),
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.symmetric(vertical: 12),
                  decoration: pw.BoxDecoration(
                    color: _statusBannerColor(saldoPendiente),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Center(
                    child: pw.Text(
                      _statusLabel(saldoPendiente),
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
                pw.SizedBox(height: 8),
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.symmetric(vertical: 18),
                  decoration: pw.BoxDecoration(
                    color: _statusPanelFill(saldoPendiente),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Center(
                    child: pw.Text(
                      '$currency${Formatters.number(saldoPendiente)}',
                      style: pw.TextStyle(
                        color: _statusTextColor(saldoPendiente),
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 24,
                      ),
                    ),
                  ),
                ),
                if (saldoPendiente < 0 && isCup) ...[
                  pw.SizedBox(height: 16),
                  pw.Container(
                    width: double.infinity,
                    padding: const pw.EdgeInsets.symmetric(vertical: 18),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.amber100,
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Center(
                      child: pw.Text(
                        'USD ${Formatters.number(_calculateWirePendiente(saldoPendiente.abs(), table.cupRateApplied ?? 1, table.percentApplied))}',
                        style: pw.TextStyle(
                          color: PdfColors.amber900,
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 24,
                        ),
                      ),
                    ),
                  ),
                  pw.SizedBox(height: 8),
                  pw.Container(
                    width: double.infinity,
                    padding: const pw.EdgeInsets.symmetric(vertical: 10),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.amber700,
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Center(
                      child: pw.Text(
                        'WIRE PENDIENTE',
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            ),
          );
        },
      ),
    );

    return pdf.save();
  }

  Future<Map<String, dynamic>> _loadCycleTablesData(AccountCycle cycle) async {
    final tables = <PaymentTableModel>[];
    final tableRows = <String, List<PaymentRowModel>>{};

    if (_tableService != null) {
      try {
        final allTables = await _tableService!.getAllTables();
        final allRows = await _tableService!.getAllRows();

        for (final tableId in cycle.tableIds) {
          try {
            final table = allTables.firstWhere((t) => t.id == tableId);
            tables.add(table);
            tableRows[tableId] =
                allRows.where((r) => r.tableId == tableId).toList();
          } catch (_) {}
        }
      } catch (_) {}
    }

    return {
      'tables': tables,
      'tableRows': tableRows,
    };
  }

  Future<Uint8List> buildCyclePdf({
    required AccountCycle cycle,
  }) async {
    final fontRegular = await PdfGoogleFonts.robotoRegular();
    final fontBold = await PdfGoogleFonts.robotoBold();
    final theme = pw.ThemeData.withFont(base: fontRegular, bold: fontBold);

    final pdf = pw.Document();

    final currency = cycle.currency;
    final totalApplied = cycle.totalPayments + cycle.totalBalanceApplied;
    final isCup = currency == 'CUP';

    final cycleData = await _loadCycleTablesData(cycle);
    final tables = cycleData['tables'] as List<PaymentTableModel>;
    final tableRowsMap =
        cycleData['tableRows'] as Map<String, List<PaymentRowModel>>;

    final payments = cycle.movements
        .where(
          (m) =>
              m.type == ClientMovementType.paymentReceived ||
              m.type == ClientMovementType.balanceApplied,
        )
        .toList();

    final paymentSections = _buildPaymentsSectionsByTable(
      tables: tables,
      tableRowsMap: tableRowsMap,
      isCup: isCup,
    );

    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.all(20),
          buildBackground: (context) => pw.Container(color: PdfColors.white),
        ),
        footer: (context) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Página ${context.pageNumber} de ${context.pagesCount}',
            style: pw.TextStyle(
              fontSize: 8,
              color: PdfColors.grey600,
            ),
          ),
        ),
        build: (context) => [
          pw.Theme(
            data: theme,
            child: pw.Column(
            children: [
              pw.Center(
                child: pw.Text(
                  'Estado de Cuenta - ${cycle.clientName}',
                  style: pw.TextStyle(
                    fontSize: 20,
                    fontWeight: pw.FontWeight.bold,
                    color: _primary,
                  ),
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Center(
                child: pw.Text(
                  'Detalles de Pagos - ${cycle.clientName} | ${Formatters.date(cycle.openedAt)}',
                  style: pw.TextStyle(
                    fontSize: 10,
                    color: PdfColors.grey700,
                  ),
                ),
              ),
              pw.SizedBox(height: 14),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                flex: 6,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Pagos',
                      style: pw.TextStyle(
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                        color: _primary,
                      ),
                    ),
                    pw.SizedBox(height: 8),
                    ...paymentSections,
                    if (paymentSections.isEmpty)
                      pw.Container(
                        padding: const pw.EdgeInsets.all(12),
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(color: PdfColors.grey400),
                          borderRadius: pw.BorderRadius.circular(4),
                          color: PdfColors.grey50,
                        ),
                        child: pw.Text(
                          'Sin pagos en este negocio',
                          style: pw.TextStyle(
                            fontSize: 9,
                            color: PdfColors.grey600,
                          ),
                        ),
                      ),
                    if (paymentSections.isNotEmpty) ...[
                      pw.SizedBox(height: 8),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 10,
                        ),
                        decoration: pw.BoxDecoration(
                          color: PdfColors.grey200,
                          borderRadius: pw.BorderRadius.circular(4),
                        ),
                        child: pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text(
                              'TOTAL GENERAL',
                              style: pw.TextStyle(
                                fontSize: 11,
                                fontWeight: pw.FontWeight.bold,
                                color: _primaryDark,
                              ),
                            ),
                            pw.Text(
                              _formatCurrency(currency, cycle.totalCharges),
                              style: pw.TextStyle(
                                fontSize: 11,
                                fontWeight: pw.FontWeight.bold,
                                color: _primaryDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              pw.SizedBox(width: 20),
              pw.Expanded(
                flex: 4,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Abonos',
                      style: pw.TextStyle(
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                        color: _successDark,
                      ),
                    ),
                    pw.SizedBox(height: 8),
                    _buildCycleAbonosTable(
                      payments: payments,
                      currency: currency,
                      totalApplied: totalApplied,
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 18),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(18),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#DCEAF6'),
              border: pw.Border.all(color: PdfColors.blue700, width: 2),
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Column(
              children: [
                pw.Text(
                  'CÁLCULO DEL SALDO',
                  style: pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                    color: _primary,
                  ),
                ),
                pw.SizedBox(height: 14),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.center,
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    _buildSummaryBox(
                      title: 'Total Pagos',
                      value: _formatCurrency(currency, cycle.totalCharges),
                      bg: _primaryLight,
                      textColor: _primaryDark,
                    ),
                    pw.SizedBox(width: 16),
                    pw.Text(
                      '-',
                      style: pw.TextStyle(
                        fontSize: 24,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.grey700,
                      ),
                    ),
                    pw.SizedBox(width: 16),
                    _buildSummaryBox(
                      title: 'Total Abonos',
                      value: _formatCurrency(currency, totalApplied),
                      bg: _successLight,
                      textColor: _successText,
                    ),
                    pw.SizedBox(width: 16),
                    pw.Text(
                      '=',
                      style: pw.TextStyle(
                        fontSize: 24,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.grey700,
                      ),
                    ),
                    pw.SizedBox(width: 16),
                    _buildSummaryBox(
                      title: 'Saldo',
                      value: _formatCurrency(currency, cycle.netBalance),
                      bg: _summarySaldoFill(cycle.netBalance),
                      textColor: _summarySaldoText(cycle.netBalance),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(vertical: 12),
            decoration: pw.BoxDecoration(
              color: _statusBannerColor(cycle.netBalance),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Center(
              child: pw.Text(
                _statusLabel(cycle.netBalance),
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(vertical: 18),
            decoration: pw.BoxDecoration(
              color: _statusPanelFill(cycle.netBalance),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Center(
              child: pw.Text(
                _formatCurrency(currency, cycle.netBalance),
                style: pw.TextStyle(
                  color: _statusTextColor(cycle.netBalance),
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 24,
                ),
              ),
            ),
          ),
        ],
            ),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  pw.Widget _buildCycleAbonosTable({
    required List<ClientLedgerEntry> payments,
    required String currency,
    required double totalApplied,
  }) {
    return pw.Table(
      border: pw.TableBorder.all(color: _border, width: 0.8),
      columnWidths: {
        0: const pw.FlexColumnWidth(1.8),
        1: const pw.FlexColumnWidth(1.8),
      },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.green100),
          children: [
            _buildPdfTableCell('Fecha', isHeader: true, fontSize: 8.5),
            _buildPdfTableCell(
              'Monto',
              isHeader: true,
              fontSize: 8.5,
              textAlign: pw.TextAlign.right,
            ),
          ],
        ),
        ...payments.map(
          (payment) => pw.TableRow(
            children: [
              _buildPdfTableCell(Formatters.date(payment.date), fontSize: 8),
              _buildPdfTableCell(
                _formatCurrency(currency, payment.amount.abs()),
                fontSize: 8,
                textAlign: pw.TextAlign.right,
              ),
            ],
          ),
        ),
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.grey200),
          children: [
            _buildPdfTableCell('TOTAL', isHeader: true, fontSize: 8.5),
            _buildPdfTableCell(
              _formatCurrency(currency, totalApplied),
              isHeader: true,
              fontSize: 8.5,
              color: _successText,
              textAlign: pw.TextAlign.right,
            ),
          ],
        ),
      ],
    );
  }

  List<pw.Widget> _buildPaymentsSectionsByTable({
    required List<PaymentTableModel> tables,
    required Map<String, List<PaymentRowModel>> tableRowsMap,
    required bool isCup,
  }) {
    final sortedTables = [...tables]..sort((a, b) => a.date.compareTo(b.date));
    final widgets = <pw.Widget>[];

    for (final table in sortedTables) {
      final rows = tableRowsMap[table.id] ?? [];

      widgets.add(
        pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 8),
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: pw.BoxDecoration(
            color: _primaryLight,
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: pw.Text(
            '${table.tableName} - ${Formatters.date(table.date)}',
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: _primaryDark,
            ),
          ),
        ),
      );

      widgets.add(
        pw.Table(
          border: pw.TableBorder.all(color: _border, width: 0.8),
          columnWidths: isCup
              ? {
                  0: const pw.FlexColumnWidth(2.6),
                  1: const pw.FlexColumnWidth(1.55),
                  2: const pw.FlexColumnWidth(1.55),
                  3: const pw.FlexColumnWidth(1.55),
                }
              : {
                  0: const pw.FlexColumnWidth(2.8),
                  1: const pw.FlexColumnWidth(1.8),
                  2: const pw.FlexColumnWidth(1.8),
                },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.blue),
              children: [
                _buildPdfTableCell(
                  'Beneficiario',
                  isHeader: true,
                  color: PdfColors.white,
                  fontSize: 8.5,
                ),
                _buildPdfTableCell(
                  'Monto Base',
                  isHeader: true,
                  color: PdfColors.white,
                  fontSize: 8.5,
                  textAlign: pw.TextAlign.right,
                ),
                _buildPdfTableCell(
                  'Monto Base + ${Formatters.number(table.percentApplied)}%',
                  isHeader: true,
                  color: PdfColors.white,
                  fontSize: 8.5,
                  textAlign: pw.TextAlign.right,
                ),
                if (isCup)
                  _buildPdfTableCell(
                    'Resultado × ${Formatters.number(table.cupRateApplied ?? 0)}',
                    isHeader: true,
                    color: PdfColors.white,
                    fontSize: 8.5,
                    textAlign: pw.TextAlign.right,
                  ),
              ],
            ),
            ...rows.map(
              (row) => pw.TableRow(
                children: [
                  _buildPdfTableCell(row.receiver, fontSize: 8),
                  _buildPdfTableCell(
                    '${Formatters.number(row.baseAmountUsd)} USD',
                    fontSize: 8,
                    textAlign: pw.TextAlign.right,
                  ),
                  _buildPdfTableCell(
                    '${Formatters.number(row.amountPlusPercentUsd)} USD',
                    fontSize: 8,
                    textAlign: pw.TextAlign.right,
                  ),
                  if (isCup)
                    _buildPdfTableCell(
                      '${Formatters.number(row.resultCup ?? 0)} CUP',
                      fontSize: 8,
                      textAlign: pw.TextAlign.right,
                    ),
                ],
              ),
            ),
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey200),
              children: [
                _buildPdfTableCell(
                  'SUBTOTAL',
                  isHeader: true,
                  fontSize: 8.5,
                  color: _primaryDark,
                ),
                _buildPdfTableCell(
                  '${Formatters.number(rows.fold<double>(0, (s, r) => s + r.baseAmountUsd))} USD',
                  isHeader: true,
                  fontSize: 8.5,
                  color: _primaryDark,
                  textAlign: pw.TextAlign.right,
                ),
                _buildPdfTableCell(
                  '${Formatters.number(rows.fold<double>(0, (s, r) => s + r.amountPlusPercentUsd))} USD',
                  isHeader: true,
                  fontSize: 8.5,
                  color: _primaryDark,
                  textAlign: pw.TextAlign.right,
                ),
                if (isCup)
                  _buildPdfTableCell(
                    '${Formatters.number(rows.fold<double>(0, (s, r) => s + (r.resultCup ?? 0)))} CUP',
                    isHeader: true,
                    fontSize: 8.5,
                    color: _primaryDark,
                    textAlign: pw.TextAlign.right,
                  ),
              ],
            ),
          ],
        ),
      );

      widgets.add(pw.SizedBox(height: 12));
    }

    return widgets;
  }

  pw.Widget _buildSummaryBox({
    required String title,
    required String value,
    required PdfColor bg,
    required PdfColor textColor,
  }) {
    return pw.Container(
      width: 180,
      padding: const pw.EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: pw.BoxDecoration(
        color: bg,
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: textColor,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 15,
              fontWeight: pw.FontWeight.bold,
              color: textColor,
            ),
            textAlign: pw.TextAlign.center,
          ),
        ],
      ),
    );
  }

  Future<List<Uint8List>> exportAllPngPagesFromPdf(
    Uint8List pdfBytes, {
    int dpi = 300,
  }) async {
    final pages = <Uint8List>[];
    final stream = Printing.raster(pdfBytes, dpi: dpi.toDouble());

    await for (final page in stream) {
      final png = await page.toPng();
      if (png.isNotEmpty) {
        pages.add(png);
      }
    }

    return pages;
  }

  Future<Uint8List> exportPngBytesFromPdf(
    Uint8List pdfBytes, {
    int dpi = 300,
  }) async {
    final pages = await exportAllPngPagesFromPdf(pdfBytes, dpi: dpi);
    if (pages.isEmpty) {
      throw Exception('No se pudo rasterizar ninguna página del PDF.');
    }
    return pages.first;
  }

  Future<Uint8List> joinPngPagesIntoLongImage(
    List<Uint8List> pages, {
    int pageSeparation = 20,
  }) async {
    if (pages.isEmpty) {
      throw Exception('No hay páginas para unir');
    }

    if (pages.length == 1) {
      return pages.first;
    }

    // Decodificar todas las páginas
    final decodedPages = <img.Image>[];
    for (final pageBytes in pages) {
      final decoded = img.decodeImage(pageBytes);
      if (decoded == null) {
        throw Exception('Error al decodificar una página PNG');
      }
      decodedPages.add(decoded);
    }

    // Calcular dimensiones de la imagen final
    int maxWidth = 0;
    int totalHeight = 0;

    for (final page in decodedPages) {
      if (page.width > maxWidth) {
        maxWidth = page.width;
      }
      totalHeight += page.height;
    }

    // Agregar separaciones
    totalHeight += pageSeparation * (decodedPages.length - 1);

    // Crear imagen larga con fondo blanco
    final longImage = img.Image(width: maxWidth, height: totalHeight);
    img.fill(longImage, color: img.ColorRgb8(255, 255, 255));

    // Pegar cada página una debajo de la otra
    int currentY = 0;
    for (final page in decodedPages) {
      // Centrar horizontalmente si la página es más angosta
      final x = (maxWidth - page.width) ~/ 2;
      img.compositeImage(longImage, page, dstX: x, dstY: currentY);
      currentY += page.height + pageSeparation;
    }

    // Codificar a PNG
    final pngBytes = img.encodePng(longImage);
    return Uint8List.fromList(pngBytes);
  }

  pw.Widget _buildPdfTableCell(
    String text, {
    bool isHeader = false,
    PdfColor? color,
    double fontSize = 10,
    pw.TextAlign? textAlign,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(6),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
          fontSize: fontSize,
          color: color ?? PdfColors.black,
        ),
        textAlign: textAlign,
      ),
    );
  }

  Future<List<String>> _savePngPages({
    required String baseName,
    required List<Uint8List> pages,
  }) async {
    final savedPaths = <String>[];
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final safeBase = baseName.replaceAll(' ', '_');

    for (int i = 0; i < pages.length; i++) {
      final name = pages.length == 1
          ? '${safeBase}_$timestamp'
          : '${safeBase}_pagina_${i + 1}_$timestamp';

      final path = await FileSaver.instance.saveFile(
        name: name,
        bytes: pages[i],
        fileExtension: 'png',
        mimeType: MimeType.png,
      );
      savedPaths.add(path);
    }

    return savedPaths;
  }

  Future<void> _sharePngPages({
    required String baseName,
    required List<Uint8List> pages,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final files = <XFile>[];
    final safeBase = baseName.replaceAll(' ', '_');

    for (int i = 0; i < pages.length; i++) {
      final fileName = pages.length == 1
          ? '${safeBase}_$timestamp.png'
          : '${safeBase}_pagina_${i + 1}_$timestamp.png';
      final filePath = '${tempDir.path}/$fileName';
      final file = File(filePath);

      if (await file.exists()) {
        await file.delete();
      }

      await file.writeAsBytes(pages[i], flush: true);
      files.add(XFile(file.path, mimeType: 'image/png'));
    }

    await Share.shareXFiles(files);
  }

  Future<void> showPdfPreview({
    required BuildContext context,
    required ClientModel client,
    required PaymentTableModel table,
    required List<PaymentRowModel> rows,
  }) async {
    final pdfBytes = await buildPdf(client: client, table: table, rows: rows);
    final fileName = buildFileName(
      tableName: table.tableName,
      date: table.date,
      clientShortName: client.shortName,
      type: table.paymentType,
      ext: 'pdf',
    );

    if (!context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            title: const Text('Vista previa PDF'),
            backgroundColor: Theme.of(ctx).colorScheme.primaryContainer,
          ),
          body: Container(
            color: Colors.white,
            child: PdfPreview(
              build: (format) => pdfBytes,
              initialPageFormat: PdfPageFormat.a4.landscape,
              canChangeOrientation: false,
              canChangePageFormat: false,
              canDebug: false,
              pdfFileName: fileName,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> showImagePreview({
    required BuildContext context,
    required ClientModel client,
    required PaymentTableModel table,
    required List<PaymentRowModel> rows,
  }) async {
    final pdfBytes = await buildPdf(client: client, table: table, rows: rows);
    final imagePages = await exportAllPngPagesFromPdf(pdfBytes);
    final baseName = buildFileName(
      tableName: table.tableName,
      date: table.date,
      clientShortName: client.shortName,
      type: table.paymentType,
      ext: 'png',
    ).replaceAll('.png', '');

    if (!context.mounted) return;

    // Si solo hay una página, ir directo a imagen por páginas
    if (imagePages.length == 1) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (ctx) => _MultiImagePreviewPage(
            title: 'Vista previa Imagen',
            imagePages: imagePages,
            baseName: baseName,
            appBarColor: Theme.of(ctx).colorScheme.primaryContainer,
          ),
        ),
      );
      return;
    }

    // Si hay múltiples páginas, mostrar opciones
    final choice = await _showImageExportChoiceDialog(context);
    if (choice == null) return;

    if (choice == 'long') {
      final longImage = await joinPngPagesIntoLongImage(imagePages);
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (ctx) => _SingleImagePreviewPage(
            title: 'Vista previa Imagen Larga',
            imageBytes: longImage,
            baseName: baseName,
            appBarColor: Theme.of(ctx).colorScheme.primaryContainer,
          ),
        ),
      );
    } else {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (ctx) => _MultiImagePreviewPage(
            title: 'Vista previa Imagen',
            imagePages: imagePages,
            baseName: baseName,
            appBarColor: Theme.of(ctx).colorScheme.primaryContainer,
          ),
        ),
      );
    }
  }

  Future<void> showAbonosPdfPreview({
    required BuildContext context,
    required ClientModel client,
    required PaymentTableModel table,
    required List<PartialPayment> abonos,
  }) async {
    final pdfBytes = await buildAbonosPdf(
      client: client,
      table: table,
      abonos: abonos,
    );
    final fileName = 'Detalle_Pagos_${client.shortName.replaceAll(' ', '_')}.pdf';

    if (!context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            title: const Text('Vista previa PDF'),
            backgroundColor: Theme.of(ctx).colorScheme.primaryContainer,
          ),
          body: Container(
            color: Colors.white,
            child: PdfPreview(
              build: (format) => pdfBytes,
              initialPageFormat: PdfPageFormat.a4,
              canChangeOrientation: false,
              canChangePageFormat: false,
              canDebug: false,
              pdfFileName: fileName,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> showAbonosImagePreview({
    required BuildContext context,
    required ClientModel client,
    required PaymentTableModel table,
    required List<PartialPayment> abonos,
  }) async {
    final pdfBytes = await buildAbonosPdf(
      client: client,
      table: table,
      abonos: abonos,
    );
    final imagePages = await exportAllPngPagesFromPdf(pdfBytes);
    final baseName = 'Detalle_Pagos_${client.shortName.replaceAll(' ', '_')}';

    if (!context.mounted) return;

    // Si solo hay una página, ir directo a imagen por páginas
    if (imagePages.length == 1) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (ctx) => _MultiImagePreviewPage(
            title: 'Vista previa Imagen',
            imagePages: imagePages,
            baseName: baseName,
            appBarColor: Theme.of(ctx).colorScheme.primaryContainer,
          ),
        ),
      );
      return;
    }

    // Si hay múltiples páginas, mostrar opciones
    final choice = await _showImageExportChoiceDialog(context);
    if (choice == null) return;

    if (choice == 'long') {
      final longImage = await joinPngPagesIntoLongImage(imagePages);
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (ctx) => _SingleImagePreviewPage(
            title: 'Vista previa Imagen Larga',
            imageBytes: longImage,
            baseName: baseName,
            appBarColor: Theme.of(ctx).colorScheme.primaryContainer,
          ),
        ),
      );
    } else {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (ctx) => _MultiImagePreviewPage(
            title: 'Vista previa Imagen',
            imagePages: imagePages,
            baseName: baseName,
            appBarColor: Theme.of(ctx).colorScheme.primaryContainer,
          ),
        ),
      );
    }
  }

  Future<void> showSaldoMovementsPdfPreview({
    required BuildContext context,
    required ClientModel client,
    required List<AdvancePayment> advancePayments,
    required List<SaldoUsage> saldoUsages,
    required double currentBalance,
  }) async {
    final pdfBytes = await buildSaldoMovementsPdf(
      client: client,
      advancePayments: advancePayments,
      saldoUsages: saldoUsages,
      currentBalance: currentBalance,
    );
    final fileName =
        'Movimientos_Saldo_${client.shortName.replaceAll(' ', '_')}.pdf';

    if (!context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            title: const Text('Vista previa PDF'),
            backgroundColor: Theme.of(ctx).colorScheme.primaryContainer,
          ),
          body: Container(
            color: Colors.white,
            child: PdfPreview(
              build: (format) => pdfBytes,
              initialPageFormat: PdfPageFormat.a4,
              canChangeOrientation: false,
              canChangePageFormat: false,
              canDebug: false,
              pdfFileName: fileName,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> showSaldoMovementsImagePreview({
    required BuildContext context,
    required ClientModel client,
    required List<AdvancePayment> advancePayments,
    required List<SaldoUsage> saldoUsages,
    required double currentBalance,
  }) async {
    final pdfBytes = await buildSaldoMovementsPdf(
      client: client,
      advancePayments: advancePayments,
      saldoUsages: saldoUsages,
      currentBalance: currentBalance,
    );
    final imagePages = await exportAllPngPagesFromPdf(pdfBytes);
    final baseName =
        'Movimientos_Saldo_${client.shortName.replaceAll(' ', '_')}';

    if (!context.mounted) return;

    // Si solo hay una página, ir directo a imagen por páginas
    if (imagePages.length == 1) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (ctx) => _MultiImagePreviewPage(
            title: 'Vista previa Imagen',
            imagePages: imagePages,
            baseName: baseName,
            appBarColor: Theme.of(ctx).colorScheme.primaryContainer,
          ),
        ),
      );
      return;
    }

    // Si hay múltiples páginas, mostrar opciones
    final choice = await _showImageExportChoiceDialog(context);
    if (choice == null) return;

    if (choice == 'long') {
      final longImage = await joinPngPagesIntoLongImage(imagePages);
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (ctx) => _SingleImagePreviewPage(
            title: 'Vista previa Imagen Larga',
            imageBytes: longImage,
            baseName: baseName,
            appBarColor: Theme.of(ctx).colorScheme.primaryContainer,
          ),
        ),
      );
    } else {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (ctx) => _MultiImagePreviewPage(
            title: 'Vista previa Imagen',
            imagePages: imagePages,
            baseName: baseName,
            appBarColor: Theme.of(ctx).colorScheme.primaryContainer,
          ),
        ),
      );
    }
  }

  Future<void> showEstadoCuentaPdfPreview({
    required BuildContext context,
    required ClientModel client,
    required PaymentTableModel table,
    required List<PaymentRowModel> rows,
    required List<PartialPayment> abonos,
  }) async {
    final pdfBytes = await buildEstadoCuentaPdf(
      client: client,
      table: table,
      rows: rows,
      abonos: abonos,
    );
    final fileName =
        'Estado_Cuenta_${client.shortName.replaceAll(' ', '_')}_${table.tableName.replaceAll(' ', '_')}.pdf';

    if (!context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            title: const Text('Vista previa PDF'),
            backgroundColor: Theme.of(ctx).colorScheme.primaryContainer,
          ),
          body: Container(
            color: Colors.white,
            child: PdfPreview(
              build: (format) => pdfBytes,
              initialPageFormat: PdfPageFormat.a4.landscape,
              canChangeOrientation: false,
              canChangePageFormat: false,
              canDebug: false,
              pdfFileName: fileName,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> showEstadoCuentaImagePreview({
    required BuildContext context,
    required ClientModel client,
    required PaymentTableModel table,
    required List<PaymentRowModel> rows,
    required List<PartialPayment> abonos,
  }) async {
    final pdfBytes = await buildEstadoCuentaPdf(
      client: client,
      table: table,
      rows: rows,
      abonos: abonos,
    );
    final imagePages = await exportAllPngPagesFromPdf(pdfBytes);
    final baseName =
        'Estado_Cuenta_${client.shortName.replaceAll(' ', '_')}_${table.tableName.replaceAll(' ', '_')}';

    if (!context.mounted) return;

    // Si solo hay una página, ir directo a imagen por páginas
    if (imagePages.length == 1) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (ctx) => _MultiImagePreviewPage(
            title: 'Vista previa Imagen',
            imagePages: imagePages,
            baseName: baseName,
            appBarColor: Theme.of(ctx).colorScheme.primaryContainer,
          ),
        ),
      );
      return;
    }

    // Si hay múltiples páginas, mostrar opciones
    final choice = await _showImageExportChoiceDialog(context);
    if (choice == null) return;

    if (choice == 'long') {
      final longImage = await joinPngPagesIntoLongImage(imagePages);
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (ctx) => _SingleImagePreviewPage(
            title: 'Vista previa Imagen Larga',
            imageBytes: longImage,
            baseName: baseName,
            appBarColor: Theme.of(ctx).colorScheme.primaryContainer,
          ),
        ),
      );
    } else {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (ctx) => _MultiImagePreviewPage(
            title: 'Vista previa Imagen',
            imagePages: imagePages,
            baseName: baseName,
            appBarColor: Theme.of(ctx).colorScheme.primaryContainer,
          ),
        ),
      );
    }
  }

  Future<void> showCyclePdfPreview({
    required BuildContext context,
    required AccountCycle cycle,
  }) async {
    final pdfBytes = await buildCyclePdf(cycle: cycle);
    final fileName =
        'Negocio_${cycle.clientName.replaceAll(' ', '_')}_${Formatters.date(cycle.openedAt).replaceAll('/', '-')}.pdf';

    if (!context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            title: const Text('Vista previa PDF'),
            backgroundColor: Theme.of(ctx).colorScheme.primaryContainer,
          ),
          body: Container(
            color: Colors.white,
            child: PdfPreview(
              build: (format) => pdfBytes,
              initialPageFormat: PdfPageFormat.a4.landscape,
              canChangeOrientation: false,
              canChangePageFormat: false,
              canDebug: false,
              pdfFileName: fileName,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> showCycleImagePreview({
    required BuildContext context,
    required AccountCycle cycle,
  }) async {
    final pdfBytes = await buildCyclePdf(cycle: cycle);
    final imagePages = await exportAllPngPagesFromPdf(pdfBytes);
    final baseName =
        'Negocio_${cycle.clientName.replaceAll(' ', '_')}_${Formatters.date(cycle.openedAt).replaceAll('/', '-')}';

    if (!context.mounted) return;

    // Si solo hay una página, ir directo a imagen por páginas
    if (imagePages.length == 1) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (ctx) => _MultiImagePreviewPage(
            title: 'Vista previa Imagen',
            imagePages: imagePages,
            baseName: baseName,
            appBarColor: Theme.of(ctx).colorScheme.primaryContainer,
          ),
        ),
      );
      return;
    }

    // Si hay múltiples páginas, mostrar opciones
    final choice = await _showImageExportChoiceDialog(context);
    if (choice == null) return;

    if (choice == 'long') {
      final longImage = await joinPngPagesIntoLongImage(imagePages);
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (ctx) => _SingleImagePreviewPage(
            title: 'Vista previa Imagen Larga',
            imageBytes: longImage,
            baseName: baseName,
            appBarColor: Theme.of(ctx).colorScheme.primaryContainer,
          ),
        ),
      );
    } else {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (ctx) => _MultiImagePreviewPage(
            title: 'Vista previa Imagen',
            imagePages: imagePages,
            baseName: baseName,
            appBarColor: Theme.of(ctx).colorScheme.primaryContainer,
          ),
        ),
      );
    }
  }

  Future<String?> _showImageExportChoiceDialog(BuildContext context) {
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Exportar imagen'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Selecciona el tipo de exportación:'),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.collections),
              title: const Text('Imagen por páginas'),
              subtitle: const Text('Una imagen separada por cada página'),
              onTap: () => Navigator.pop(context, 'pages'),
            ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.view_column),
              title: const Text('Imagen larga'),
              subtitle: const Text('Una sola imagen vertical con todas las páginas'),
              onTap: () => Navigator.pop(context, 'long'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
  }

  Future<String?> exportPngAndSave({
    required ClientModel client,
    required PaymentTableModel table,
    required List<PaymentRowModel> rows,
  }) async {
    final pdfBytes = await buildPdf(client: client, table: table, rows: rows);
    final imagePages = await exportAllPngPagesFromPdf(pdfBytes);
    final baseName = buildFileName(
      tableName: table.tableName,
      date: table.date,
      clientShortName: client.shortName,
      type: table.paymentType,
      ext: 'png',
    ).replaceAll('.png', '');

    try {
      final paths = await _savePngPages(baseName: baseName, pages: imagePages);
      return paths.isNotEmpty ? paths.first : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> exportPdfAndShare({
    required ClientModel client,
    required PaymentTableModel table,
    required List<PaymentRowModel> rows,
  }) async {
    final pdfBytes = await buildPdf(client: client, table: table, rows: rows);
    final fileName = buildFileName(
      tableName: table.tableName,
      date: table.date,
      clientShortName: client.shortName,
      type: table.paymentType,
      ext: 'pdf',
    );

    await Share.shareXFiles([
      XFile.fromData(
        pdfBytes,
        name: fileName,
        mimeType: 'application/pdf',
      ),
    ]);
  }
}

class _MultiImagePreviewPage extends StatelessWidget {
  final String title;
  final List<Uint8List> imagePages;
  final String baseName;
  final Color appBarColor;

  const _MultiImagePreviewPage({
    required this.title,
    required this.imagePages,
    required this.baseName,
    required this.appBarColor,
  });

  Future<void> _shareAll(BuildContext context) async {
    final tempDir = await getTemporaryDirectory();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final files = <XFile>[];
    final safeBase = baseName.replaceAll(' ', '_');

    for (int i = 0; i < imagePages.length; i++) {
      final fileName = imagePages.length == 1
          ? '${safeBase}_$timestamp.png'
          : '${safeBase}_pagina_${i + 1}_$timestamp.png';
      final filePath = '${tempDir.path}/$fileName';
      final file = File(filePath);

      if (await file.exists()) {
        await file.delete();
      }

      await file.writeAsBytes(imagePages[i], flush: true);
      files.add(XFile(file.path, mimeType: 'image/png'));
    }

    await Share.shareXFiles(files);
  }

  Future<void> _saveAll(BuildContext context) async {
    for (int i = 0; i < imagePages.length; i++) {
      final name =
          imagePages.length == 1 ? baseName : '${baseName}_pagina_${i + 1}';

      await FileSaver.instance.saveFile(
        name: name,
        bytes: imagePages[i],
        fileExtension: 'png',
        mimeType: MimeType.png,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(title),
        backgroundColor: appBarColor,
        actions: [
          IconButton(
            tooltip: 'Compartir',
            icon: const Icon(Icons.share),
            onPressed: () async {
              try {
                await _shareAll(context);
              } catch (_) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Error al compartir la imagen')),
                );
              }
            },
          ),
          IconButton(
            tooltip: 'Guardar',
            icon: const Icon(Icons.save),
            onPressed: () async {
              try {
                await _saveAll(context);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      imagePages.length == 1
                          ? 'Imagen guardada correctamente'
                          : '${imagePages.length} imágenes guardadas correctamente',
                    ),
                  ),
                );
              } catch (_) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Error al guardar la imagen')),
                );
              }
            },
          ),
        ],
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        color: Colors.white,
        child: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: imagePages.length,
          separatorBuilder: (_, __) => const SizedBox(height: 24),
          itemBuilder: (context, index) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (imagePages.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Página ${index + 1} de ${imagePages.length}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                Container(
                  color: Colors.white,
                  child: InteractiveViewer(
                    panEnabled: true,
                    minScale: 0.5,
                    maxScale: 4.0,
                    child: Image.memory(
                      imagePages[index],
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SingleImagePreviewPage extends StatelessWidget {
  final String title;
  final Uint8List imageBytes;
  final String baseName;
  final Color appBarColor;

  const _SingleImagePreviewPage({
    required this.title,
    required this.imageBytes,
    required this.baseName,
    required this.appBarColor,
  });

  Future<void> _share(BuildContext context) async {
    final tempDir = await getTemporaryDirectory();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final safeBase = baseName.replaceAll(' ', '_');
    final fileName = '${safeBase}_larga_$timestamp.png';
    final filePath = '${tempDir.path}/$fileName';
    final file = File(filePath);

    if (await file.exists()) {
      await file.delete();
    }

    await file.writeAsBytes(imageBytes, flush: true);
    await Share.shareXFiles([XFile(file.path, mimeType: 'image/png')]);
  }

  Future<void> _save(BuildContext context) async {
    final safeBase = baseName.replaceAll(' ', '_');
    await FileSaver.instance.saveFile(
      name: '${safeBase}_larga',
      bytes: imageBytes,
      fileExtension: 'png',
      mimeType: MimeType.png,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(title),
        backgroundColor: appBarColor,
        actions: [
          IconButton(
            tooltip: 'Compartir',
            icon: const Icon(Icons.share),
            onPressed: () async {
              try {
                await _share(context);
              } catch (_) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Error al compartir la imagen')),
                );
              }
            },
          ),
          IconButton(
            tooltip: 'Guardar',
            icon: const Icon(Icons.save),
            onPressed: () async {
              try {
                await _save(context);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Imagen larga guardada correctamente')),
                );
              } catch (_) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Error al guardar la imagen')),
                );
              }
            },
          ),
        ],
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        color: Colors.white,
        child: InteractiveViewer(
          panEnabled: true,
          minScale: 0.5,
          maxScale: 4.0,
          child: SingleChildScrollView(
            child: Image.memory(
              imageBytes,
              fit: BoxFit.contain,
              gaplessPlayback: true,
              filterQuality: FilterQuality.high,
            ),
          ),
        ),
      ),
    );
  }
}