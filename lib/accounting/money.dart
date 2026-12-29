import '../models/ledger.dart';

double roundMoney(double value) => (value * 100).round() / 100;

String currencyCode(Currency currency) =>
    currency == Currency.usd ? 'USD' : 'CAD';

String formatMoney(
  double value, {
  bool signed = false,
  Currency? currency,
}) {
  final rounded = roundMoney(value);
  final negative = rounded < 0;
  final abs = rounded.abs();
  final whole = abs.floor();
  final cents = ((abs - whole) * 100).round().clamp(0, 99);
  final wholeText = _groupThousands(whole);
  final amount = '$wholeText.${cents.toString().padLeft(2, '0')}';
  final String body;
  if (signed) {
    if (rounded > 0) {
      body = '+\$$amount';
    } else if (rounded < 0) {
      body = '−\$$amount';
    } else {
      body = '\$$amount';
    }
  } else {
    body = negative ? '−\$$amount' : '\$$amount';
  }
  if (currency == null) return body;
  return '$body ${currencyCode(currency)}';
}

String formatShares(double shares) {
  if (shares == shares.roundToDouble()) {
    return shares.round().toString();
  }
  return shares.toStringAsFixed(2);
}

String formatDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[date.month - 1]} ${date.day}, ${date.year}';
}

String formatMonthYear(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[date.month - 1]} ${date.year}';
}

String _groupThousands(int value) {
  final digits = value.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final remaining = digits.length - i;
    buffer.write(digits[i]);
    if (remaining > 1 && remaining % 3 == 1) {
      buffer.write(',');
    }
  }
  return buffer.toString();
}
