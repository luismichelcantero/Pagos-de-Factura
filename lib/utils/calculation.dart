import 'package:pago_de_facturas/models/payment_table.dart';

class Calculator {
  // amount plus percent
  static double plusPercent(double base, double percent) => base + (base * (percent / 100));

  static double? toCupIfNeeded({required double amountPlusPercentUsd, required PaymentType type, double? cupRate}) {
    if (type == PaymentType.cup && cupRate != null) {
      return amountPlusPercentUsd * cupRate;
    }
    return null;
  }
}
