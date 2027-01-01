class UnitConverter {
  const UnitConverter._();

  static const double _lbPerKg = 2.2046226218;
  static const double _cmPerInch = 2.54;

  static bool isImperial(String? unitSystem) => unitSystem == 'imperial';

  static String weightUnit(String? unitSystem, {bool arabic = false}) {
    if (isImperial(unitSystem)) return arabic ? 'رطل' : 'lb';
    return arabic ? 'كغ' : 'kg';
  }

  static String lengthUnit(String? unitSystem, {bool arabic = false}) {
    if (isImperial(unitSystem)) return arabic ? 'إنش' : 'in';
    return arabic ? 'سم' : 'cm';
  }

  static double kgToDisplay(double kg, String? unitSystem) =>
      isImperial(unitSystem) ? kg * _lbPerKg : kg;

  static double displayToKg(double value, String? unitSystem) =>
      isImperial(unitSystem) ? value / _lbPerKg : value;

  static double cmToDisplay(double cm, String? unitSystem) =>
      isImperial(unitSystem) ? cm / _cmPerInch : cm;

  static double displayToCm(double value, String? unitSystem) =>
      isImperial(unitSystem) ? value * _cmPerInch : value;

  static String formatWeight(
    double kg,
    String? unitSystem, {
    int decimals = 1,
    bool arabic = false,
  }) {
    final val = kgToDisplay(kg, unitSystem);
    final unit = weightUnit(unitSystem, arabic: arabic);
    return '${val.toStringAsFixed(decimals)} $unit';
  }
}
