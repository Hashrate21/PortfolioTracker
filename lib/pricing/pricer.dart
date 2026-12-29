import 'dart:math' as math;

import '../models/ledger.dart';
import 'option_math.dart';

class PricerForm {
  const PricerForm({
    this.right = OptionRight.put,
    this.side = TradeSide.sell,
    this.currency = Currency.usd,
    this.spot = '',
    this.strike = '',
    this.expiry = '',
    this.dte = '',
    this.bid = '',
    this.ask = '',
    this.impliedVol = '',
    this.yourVol = '',
    this.rate = '4.0',
    this.dividend = '0',
    this.contracts = '1',
  });

  final OptionRight right;
  final TradeSide side;
  final Currency currency;
  final String spot;
  final String strike;
  final String expiry;
  final String dte;
  final String bid;
  final String ask;
  final String impliedVol;
  final String yourVol;
  final String rate;
  final String dividend;
  final String contracts;

  PricerForm copyWith({
    OptionRight? right,
    TradeSide? side,
    Currency? currency,
    String? spot,
    String? strike,
    String? expiry,
    String? dte,
    String? bid,
    String? ask,
    String? impliedVol,
    String? yourVol,
    String? rate,
    String? dividend,
    String? contracts,
  }) {
    return PricerForm(
      right: right ?? this.right,
      side: side ?? this.side,
      currency: currency ?? this.currency,
      spot: spot ?? this.spot,
      strike: strike ?? this.strike,
      expiry: expiry ?? this.expiry,
      dte: dte ?? this.dte,
      bid: bid ?? this.bid,
      ask: ask ?? this.ask,
      impliedVol: impliedVol ?? this.impliedVol,
      yourVol: yourVol ?? this.yourVol,
      rate: rate ?? this.rate,
      dividend: dividend ?? this.dividend,
      contracts: contracts ?? this.contracts,
    );
  }

  Map<String, Object?> toJson() => {
        'right': right.name,
        'side': side.name,
        'currency': currency.name,
        'spot': spot,
        'strike': strike,
        'expiry': expiry,
        'dte': dte,
        'bid': bid,
        'ask': ask,
        'impliedVol': impliedVol,
        'yourVol': yourVol,
        'rate': rate,
        'dividend': dividend,
        'contracts': contracts,
      };

  factory PricerForm.fromJson(Map<String, Object?> json) {
    String text(String key, [String fallback = '']) =>
        (json[key] as String?) ?? fallback;
    return PricerForm(
      right: json['right'] == 'call' ? OptionRight.call : OptionRight.put,
      side: json['side'] == 'buy' ? TradeSide.buy : TradeSide.sell,
      currency: json['currency'] == 'cad' ? Currency.cad : Currency.usd,
      spot: text('spot'),
      strike: text('strike'),
      expiry: text('expiry'),
      dte: text('dte'),
      bid: text('bid'),
      ask: text('ask'),
      impliedVol: text('impliedVol'),
      yourVol: text('yourVol'),
      rate: text('rate', '4.0'),
      dividend: text('dividend', '0'),
      contracts: text('contracts', '1'),
    );
  }
}

class QuoteRange {
  const QuoteRange({
    required this.bid,
    required this.ask,
    required this.mid,
    required this.fairValue,
    required this.low,
    required this.high,
    required this.bidPosition,
    required this.askPosition,
    required this.midPosition,
    required this.fairPosition,
    required this.fairFraction,
    required this.note,
  });

  final double bid;
  final double ask;
  final double mid;
  final double fairValue;
  final double low;
  final double high;
  final double bidPosition;
  final double askPosition;
  final double midPosition;
  final double fairPosition;
  final double? fairFraction;
  final String? note;
}

class PricerResult {
  const PricerResult({
    required this.dte,
    required this.bid,
    required this.ask,
    required this.mid,
    required this.fairValue,
    required this.europeanValue,
    required this.fairContract,
    required this.range,
    required this.yourVol,
    required this.impliedVol,
    required this.impliedVolSolved,
    required this.chanceItm,
    required this.greeks,
    required this.impliedGreeks,
    required this.breakeven,
    required this.capitalAtRisk,
    required this.periodReturn,
    required this.annualizedReturn,
    required this.contracts,
  });

  final int dte;
  final double? bid;
  final double? ask;
  final double? mid;
  final double fairValue;
  final double europeanValue;
  final double fairContract;
  final QuoteRange? range;
  final double yourVol;
  final double? impliedVol;
  final bool impliedVolSolved;
  final double chanceItm;
  final OptionGreeks greeks;
  final OptionGreeks? impliedGreeks;
  final double breakeven;
  final double capitalAtRisk;
  final double? periodReturn;
  final double? annualizedReturn;
  final int contracts;
}

class PricerEvaluation {
  const PricerEvaluation({this.result, this.error});

  final PricerResult? result;
  final String? error;
}

PricerEvaluation evaluatePricer(PricerForm form, {required DateTime today}) {
  final spot = _positive(form.spot, 'Enter a stock price greater than zero.');
  if (spot.error != null) return PricerEvaluation(error: spot.error);
  final strike =
      _positive(form.strike, 'Enter a strike greater than zero.');
  if (strike.error != null) return PricerEvaluation(error: strike.error);
  final yourVol = _positive(
    form.yourVol,
    'Enter your volatility estimate greater than zero.',
  );
  if (yourVol.error != null) return PricerEvaluation(error: yourVol.error);
  final rate = _number(form.rate, 'Enter a risk-free rate.');
  if (rate.error != null) return PricerEvaluation(error: rate.error);
  final dividend = _number(form.dividend, 'Enter a dividend yield.');
  if (dividend.error != null) return PricerEvaluation(error: dividend.error);
  if (dividend.value! < 0) {
    return const PricerEvaluation(error: 'Dividend yield cannot be negative.');
  }
  final contracts = _positiveInt(form.contracts);
  if (contracts.error != null) return PricerEvaluation(error: contracts.error);

  final dte = _daysToExpiry(form, today);
  if (dte.error != null) return PricerEvaluation(error: dte.error);

  final bid = _optionalPositive(form.bid, 'Bid must be greater than zero.');
  if (bid.error != null) return PricerEvaluation(error: bid.error);
  final ask = _optionalPositive(form.ask, 'Ask must be greater than zero.');
  if (ask.error != null) return PricerEvaluation(error: ask.error);
  if (bid.value != null && ask.value != null && bid.value! > ask.value!) {
    return const PricerEvaluation(error: 'Bid cannot be above the ask.');
  }

  double? mid;
  if (bid.value != null && ask.value != null) {
    mid = (bid.value! + ask.value!) / 2;
  }

  double? impliedVol;
  var impliedVolSolved = false;
  if (form.impliedVol.trim().isNotEmpty) {
    final parsed = _positive(
      form.impliedVol,
      'Implied volatility must be greater than zero.',
    );
    if (parsed.error != null) return PricerEvaluation(error: parsed.error);
    impliedVol = parsed.value! / 100;
  } else if (mid != null) {
    impliedVol = impliedVolatility(
      OptionInputs(
        right: form.right,
        spot: spot.value!,
        strike: strike.value!,
        years: dte.value! / 365,
        volatility: 0.2,
        rate: rate.value! / 100,
        dividendYield: dividend.value! / 100,
      ),
      mid,
    );
    impliedVolSolved = impliedVol != null;
  }

  final inputs = OptionInputs(
    right: form.right,
    spot: spot.value!,
    strike: strike.value!,
    years: dte.value! / 365,
    volatility: yourVol.value! / 100,
    rate: rate.value! / 100,
    dividendYield: dividend.value! / 100,
  );

  late final double fair;
  late final OptionGreeks greeks;
  try {
    fair = binomialPrice(inputs);
    greeks = binomialGreeks(inputs);
  } on ArgumentError {
    return const PricerEvaluation(
      error: 'These inputs are outside the range this model can price.',
    );
  }

  final european = blackScholesPrice(inputs);
  OptionGreeks? impliedGreeks;
  if (impliedVol != null) {
    impliedGreeks = binomialGreeks(
      OptionInputs(
        right: form.right,
        spot: spot.value!,
        strike: strike.value!,
        years: dte.value! / 365,
        volatility: impliedVol,
        rate: rate.value! / 100,
        dividendYield: dividend.value! / 100,
      ),
    );
  }

  final multiplier = 100 * contracts.value!;
  final breakeven = form.right == OptionRight.put
      ? strike.value! - fair
      : strike.value! + fair;
  final capital = _capitalAtRisk(
    form: form,
    spot: spot.value!,
    strike: strike.value!,
    premium: fair,
    contracts: contracts.value!,
  );
  double? periodReturn;
  double? annualized;
  if (capital > 0) {
    periodReturn = (fair * multiplier) / capital;
    if (dte.value! > 0) {
      annualized = periodReturn * 365 / dte.value!;
    }
  }

  final range = bid.value != null && ask.value != null
      ? quoteRange(bid: bid.value!, ask: ask.value!, fairValue: fair)
      : null;

  return PricerEvaluation(
    result: PricerResult(
      dte: dte.value!,
      bid: bid.value,
      ask: ask.value,
      mid: mid,
      fairValue: fair,
      europeanValue: european,
      fairContract: fair * multiplier,
      range: range,
      yourVol: yourVol.value! / 100,
      impliedVol: impliedVol,
      impliedVolSolved: impliedVolSolved,
      chanceItm: chanceInTheMoney(inputs),
      greeks: greeks,
      impliedGreeks: impliedGreeks,
      breakeven: breakeven,
      capitalAtRisk: capital,
      periodReturn: periodReturn,
      annualizedReturn: annualized,
      contracts: contracts.value!,
    ),
  );
}

/// Place bid, ask, mid, and fair value on a 0–1 bar.
/// The bar runs from bid to ask, and extends when fair value sits outside that spread.
QuoteRange quoteRange({
  required double bid,
  required double ask,
  required double fairValue,
}) {
  final mid = (bid + ask) / 2;
  final spread = ask - bid;
  final pad = spread > 0 ? spread * 0.12 : math.max(fairValue.abs() * 0.12, 0.01);
  var low = bid;
  var high = ask;
  String? note;
  if (fairValue < bid) {
    low = fairValue - pad;
    note = 'Fair value is below the bid';
  } else if (fairValue > ask) {
    high = fairValue + pad;
    note = 'Fair value is above the ask';
  }
  if (high <= low) {
    high = low + 0.01;
  }

  double position(double value) => ((value - low) / (high - low)).clamp(0.0, 1.0);

  return QuoteRange(
    bid: bid,
    ask: ask,
    mid: mid,
    fairValue: fairValue,
    low: low,
    high: high,
    bidPosition: position(bid),
    askPosition: position(ask),
    midPosition: position(mid),
    fairPosition: position(fairValue),
    fairFraction: spread > 0 ? (fairValue - bid) / spread : null,
    note: note,
  );
}

double _capitalAtRisk({
  required PricerForm form,
  required double spot,
  required double strike,
  required double premium,
  required int contracts,
}) {
  final multiplier = 100 * contracts;
  if (form.side == TradeSide.buy) return premium * multiplier;
  if (form.right == OptionRight.put) {
    return strike * multiplier - premium * multiplier;
  }
  return spot * multiplier;
}

class _Parsed<T> {
  const _Parsed(this.value, this.error);
  final T? value;
  final String? error;
}

_Parsed<double> _positive(String raw, String message) {
  final parsed = double.tryParse(raw.trim());
  if (parsed == null || parsed <= 0) return _Parsed(null, message);
  return _Parsed(parsed, null);
}

_Parsed<double> _number(String raw, String message) {
  final parsed = double.tryParse(raw.trim());
  if (parsed == null) return _Parsed(null, message);
  return _Parsed(parsed, null);
}

_Parsed<double> _optionalPositive(String raw, String message) {
  if (raw.trim().isEmpty) return const _Parsed(null, null);
  return _positive(raw, message);
}

_Parsed<int> _positiveInt(String raw) {
  final parsed = int.tryParse(raw.trim());
  if (parsed == null || parsed <= 0) {
    return const _Parsed(null, 'Enter a contract count of at least 1.');
  }
  return _Parsed(parsed, null);
}

_Parsed<int> _daysToExpiry(PricerForm form, DateTime today) {
  final day = DateTime(today.year, today.month, today.day);
  if (form.expiry.trim().isNotEmpty) {
    final expiry = DateTime.tryParse(form.expiry.trim());
    if (expiry == null) {
      return const _Parsed(null, 'Enter the expiry as YYYY-MM-DD.');
    }
    final expiryDay = DateTime(expiry.year, expiry.month, expiry.day);
    final dte = expiryDay.difference(day).inDays;
    if (dte < 0) {
      return const _Parsed(null, 'Expiry is in the past.');
    }
    return _Parsed(dte, null);
  }
  final parsed = int.tryParse(form.dte.trim());
  if (parsed == null) {
    return const _Parsed(null, 'Enter an expiry date or days to expiry.');
  }
  if (parsed < 0) {
    return const _Parsed(null, 'Days to expiry cannot be negative.');
  }
  return _Parsed(parsed, null);
}
